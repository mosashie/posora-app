// lib/lan/lan_server.dart
//
// Runs on the MAIN PC. Other PCs in the shop talk to it over the local
// network; it runs their database calls on the one real SQLite file.
//
//   GET  /info    who am I (no password — used to find the main PC)
//   POST /pair    exchange the 6-digit pairing code for a private token
//   POST /rpc     one database call (needs the token)
//   WS   /events  pushes "these tables changed" so every PC refreshes live
//
// Everything except /info and /pair needs a paired PC's token.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import 'package:posora/db/database_helper.dart';
import 'package:posora/lan/lan_config.dart';
import 'package:posora/lan/lan_protocol.dart';
import 'package:posora/utils/utils.dart';

class _RollbackSignal implements Exception {}

class _Tx {
  final String id;
  late Transaction txn;
  final Completer<bool> finish = Completer<bool>();
  late Future<void> done;
  final Set<String> tables = {};
  Timer? idle;
  _Tx(this.id);
}

class LanServer {
  LanServer._();
  static final LanServer instance = LanServer._();

  /// Shown on a client that looks for the main PC.
  String Function() storeName = () => 'Posora';

  HttpServer? _http;
  RawDatagramSocket? _udp;
  Database? _db;
  StreamSubscription<String>? _changeSub;
  Timer? _flushTimer;

  final Map<String, _Tx> _txs = {};
  final Map<WebSocket, String> _sockets = {}; // socket → device id
  final Set<String> _pending = {};

  int _pairFails = 0;
  DateTime? _pairLockedUntil;

  /// device id → number of live connections (the settings screen shows it).
  final ValueNotifier<Set<String>> onlineDevices = ValueNotifier({});
  String? startError;

  bool get running => _http != null;

  // ── start / stop ──────────────────────────────────────────────────────────

  Future<void> start(Database db) async {
    if (_http != null) return;
    startError = null;
    _db = db;
    final cfg = LanConfig.instance;
    try {
      _http = await HttpServer.bind(InternetAddress.anyIPv4, cfg.port);
    } catch (e) {
      startError =
          'Could not start sharing on port ${cfg.port}. Is another program using it? ($e)';
      debugPrint('[LAN] $startError');
      return;
    }
    _http!.listen(_onRequest, onError: (_) {});

    // Changes made on the main PC itself → tell the other PCs.
    _changeSub = DatabaseHelper.instance.onChange.listen((t) {
      _pending.add(t);
      _flushTimer ??= Timer(const Duration(milliseconds: 120), _flush);
    });

    await _startDiscovery();
    debugPrint('[LAN] main PC sharing on port ${cfg.port}');
  }

  Future<void> stop() async {
    await _changeSub?.cancel();
    _changeSub = null;
    _flushTimer?.cancel();
    _flushTimer = null;
    for (final tx in _txs.values.toList()) {
      _abort(tx);
    }
    for (final ws in _sockets.keys.toList()) {
      try {
        await ws.close();
      } catch (_) {}
    }
    _sockets.clear();
    onlineDevices.value = {};
    _udp?.close();
    _udp = null;
    await _http?.close(force: true);
    _http = null;
  }

  // ── discovery (UDP broadcast: "is there a Posora main PC here?") ──────────

  Future<void> _startDiscovery() async {
    try {
      final s = await RawDatagramSocket.bind(
          InternetAddress.anyIPv4, LanConfig.discoveryPort,
          reuseAddress: true);
      _udp = s;
      s.listen((e) {
        if (e != RawSocketEvent.read) return;
        final d = s.receive();
        if (d == null) return;
        if (utf8.decode(d.data, allowMalformed: true).trim() != 'POSORA?') {
          return;
        }
        final reply = utf8.encode(
            'POSORA!|${storeName().replaceAll('|', ' ')}|${LanConfig.instance.port}');
        s.send(reply, d.address, d.port);
      });
    } catch (e) {
      debugPrint('[LAN] discovery off: $e'); // typing the IP still works
    }
  }

  // ── HTTP ──────────────────────────────────────────────────────────────────

  Future<void> _onRequest(HttpRequest req) async {
    try {
      final path = req.uri.path;
      if (req.method == 'GET' && path == '/info') {
        return _json(req, {
          'app': 'posora',
          'proto': lanProtocolVersion,
          'name': storeName(),
        });
      }
      if (req.method == 'POST' && path == '/pair') {
        return await _pair(req);
      }

      final dev = _deviceFor(req);
      if (dev == null) {
        return _json(req, {'ok': false, 'error': 'Not paired'}, status: 401);
      }

      if (path == '/events' && WebSocketTransformer.isUpgradeRequest(req)) {
        final ws = await WebSocketTransformer.upgrade(req);
        ws.pingInterval = const Duration(seconds: 15);
        _sockets[ws] = dev.id;
        _refreshOnline();
        ws.listen((_) {}, onDone: () {
          _sockets.remove(ws);
          _refreshOnline();
        }, onError: (_) {
          _sockets.remove(ws);
          _refreshOnline();
        });
        return;
      }

      if (req.method == 'POST' && path == '/rpc') {
        return await _rpc(req);
      }

      _json(req, {'ok': false, 'error': 'Not found'}, status: 404);
    } catch (e) {
      try {
        _json(req, {'ok': false, 'error': e.toString()});
      } catch (_) {}
    }
  }

  PairedDevice? _deviceFor(HttpRequest req) {
    final h = req.headers.value('authorization') ?? '';
    final token = h.startsWith('Bearer ') ? h.substring(7).trim() : '';
    return LanConfig.instance.deviceForToken(token);
  }

  void _json(HttpRequest req, Object body, {int status = 200}) {
    req.response
      ..statusCode = status
      ..headers.contentType = ContentType.json
      ..write(jsonEncode(body));
    req.response.close();
  }

  Future<void> _pair(HttpRequest req) async {
    final now = DateTime.now();
    if (_pairLockedUntil != null && now.isBefore(_pairLockedUntil!)) {
      return _json(req,
          {'ok': false, 'error': 'Too many wrong codes. Wait a minute.'});
    }
    final body = jsonDecode(await utf8.decoder.bind(req).join()) as Map;
    final code = (body['code'] as String? ?? '').trim();
    final cfg = LanConfig.instance;
    if (code.isEmpty || code != cfg.pairingCode) {
      _pairFails++;
      if (_pairFails >= 5) {
        _pairFails = 0;
        _pairLockedUntil = now.add(const Duration(minutes: 1));
      }
      return _json(req, {'ok': false, 'error': 'Wrong pairing code.'});
    }
    _pairFails = 0;
    final token = LanConfig.newToken();
    final name = ((body['name'] as String?) ?? '').trim();
    cfg.devices.add(PairedDevice(
      id: newId(),
      name: name.isEmpty ? 'PC ${cfg.devices.length + 2}' : name,
      tokenHash: LanConfig.hashToken(token),
      pairedAt: now,
    ));
    await cfg.save();
    _json(req, {'ok': true, 'token': token});
  }

  // ── database calls ────────────────────────────────────────────────────────

  Future<void> _rpc(HttpRequest req) async {
    final raw = await utf8.decoder.bind(req).join();
    final op = decodeVal(jsonDecode(raw)) as Map<String, dynamic>;
    try {
      final result = await _run(op);
      _json(req, {'ok': true, 'result': encodeVal(result)});
    } catch (e) {
      _json(req, {'ok': false, 'error': e.toString()});
    }
  }

  Future<Object?> _run(Map<String, dynamic> op) async {
    final db = _db!;
    switch (op['op']) {
      case 'tx.begin':
        return _begin(db);
      case 'tx.commit':
        return _finish(op['tx'] as String, commit: true);
      case 'tx.rollback':
        return _finish(op['tx'] as String, commit: false);
    }

    final txId = op['tx'] as String?;
    final written = tablesWritten(op);
    if (txId == null) {
      final r = await applyOp(db, op);
      _announce(written);
      return r;
    }
    final tx = _txs[txId];
    if (tx == null) {
      throw StateError('The transaction expired. Please try again.');
    }
    _arm(tx);
    final r = await applyOp(tx.txn, op);
    tx.tables.addAll(written);
    return r;
  }

  // ── transactions ──────────────────────────────────────────────────────────
  // One at a time (SQLite). A client that vanishes mid-transaction is rolled
  // back after 25 s so it can never block the shop.

  Future<String> _begin(Database db) async {
    final tx = _Tx(newId());
    final ready = Completer<void>();
    _txs[tx.id] = tx;
    tx.done = () async {
      try {
        await db.transaction((txn) async {
          tx.txn = txn;
          if (!ready.isCompleted) ready.complete();
          final commit = await tx.finish.future;
          if (!commit) throw _RollbackSignal();
        });
      } on _RollbackSignal {
        // rolled back on purpose
      } catch (e) {
        if (!ready.isCompleted) ready.completeError(e);
      }
    }();
    try {
      await ready.future;
    } catch (_) {
      _txs.remove(tx.id);
      rethrow;
    }
    _arm(tx);
    return tx.id;
  }

  void _arm(_Tx tx) {
    tx.idle?.cancel();
    tx.idle = Timer(const Duration(seconds: 25), () => _abort(tx));
  }

  void _abort(_Tx tx) {
    tx.idle?.cancel();
    if (!tx.finish.isCompleted) tx.finish.complete(false);
    _txs.remove(tx.id);
  }

  Future<Object?> _finish(String id, {required bool commit}) async {
    final tx = _txs.remove(id);
    if (tx == null) {
      if (commit) throw StateError('The transaction expired. Please try again.');
      return null;
    }
    tx.idle?.cancel();
    if (!tx.finish.isCompleted) tx.finish.complete(commit);
    await tx.done;
    if (commit) _announce(tx.tables);
    return null;
  }

  // ── live refresh ──────────────────────────────────────────────────────────

  /// A client changed these tables: refresh the main PC's own screens now.
  /// (DatabaseHelper.notifyChange also reaches [_changeSub] above, which
  /// forwards it to every connected PC.)
  void _announce(Set<String> tables) {
    for (final t in tables) {
      DatabaseHelper.instance.notifyChange(t);
    }
  }

  void _flush() {
    _flushTimer = null;
    if (_pending.isEmpty) return;
    final msg = jsonEncode({'t': 'change', 'tables': _pending.toList()});
    _pending.clear();
    for (final ws in _sockets.keys.toList()) {
      try {
        ws.add(msg);
      } catch (_) {}
    }
  }

  void _refreshOnline() {
    onlineDevices.value = _sockets.values.toSet();
  }

  /// Removes a PC's access and drops its connection.
  Future<void> kick(String deviceId) async {
    await LanConfig.instance.removeDevice(deviceId);
    for (final e in _sockets.entries.toList()) {
      if (e.value == deviceId) {
        try {
          await e.key.close();
        } catch (_) {}
        _sockets.remove(e.key);
      }
    }
    _refreshOnline();
  }
}
