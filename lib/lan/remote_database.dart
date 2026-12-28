// lib/lan/remote_database.dart
//
// The database an EXTRA PC uses. It looks exactly like a normal sqflite
// Database to the rest of the app (same query / insert / update / delete /
// transaction / batch methods), but every call is sent to the main PC.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import 'package:posora/db/database_helper.dart';
import 'package:posora/lan/lan_config.dart';
import 'package:posora/lan/lan_protocol.dart';

/// The main PC cannot be reached (switched off, wifi down, wrong address…).
class LanOfflineException implements Exception {
  final String message;
  LanOfflineException([this.message = 'Cannot reach the main PC.']);
  @override
  String toString() => message;
}

/// The main PC refused this PC (it was removed, or the token is wrong).
class LanAuthException implements Exception {
  @override
  String toString() =>
      'The main PC no longer knows this PC. Connect to it again in Settings.';
}

/// A database error that happened on the main PC (same message as there).
class RemoteDbException implements Exception {
  final String message;
  RemoteDbException(this.message);
  @override
  String toString() => message;
}

enum LanLinkState { connected, reconnecting }

// ═══════════════════════════════════════════════════════════════════════════
//  LanClient — HTTP calls + the live "tables changed" channel
// ═══════════════════════════════════════════════════════════════════════════

class LanClient {
  LanClient._();
  static final LanClient instance = LanClient._();

  final ValueNotifier<LanLinkState> state =
      ValueNotifier(LanLinkState.reconnecting);

  late String _host;
  late int _port;
  late String _token;

  final HttpClient _http = HttpClient()
    ..connectionTimeout = const Duration(seconds: 4)
    ..idleTimeout = const Duration(seconds: 30);

  WebSocket? _ws;
  bool _stopped = false;
  Timer? _retry;

  void configure(String host, int port, String token) {
    _host = host;
    _port = port;
    _token = token;
  }

  Uri _uri(String path) => Uri.parse('http://$_host:$_port$path');

  // ── one-off helpers used by the connect screens (no token needed) ─────────

  static Future<Map<String, dynamic>> info(String host, int port) async {
    final c = HttpClient()..connectionTimeout = const Duration(seconds: 4);
    try {
      final req = await c
          .getUrl(Uri.parse('http://$host:$port/info'))
          .timeout(const Duration(seconds: 5));
      final res = await req.close().timeout(const Duration(seconds: 5));
      final body = await utf8.decoder.bind(res).join();
      final j = jsonDecode(body) as Map<String, dynamic>;
      if (j['app'] != 'posora') throw const FormatException('not posora');
      return j;
    } on SocketException {
      throw LanOfflineException(
          'Cannot reach $host:$port. Check the address and that Posora is open on the main PC.');
    } on TimeoutException {
      throw LanOfflineException(
          'No answer from $host:$port. Check the address and the firewall on the main PC.');
    } on FormatException {
      throw LanOfflineException('That address is not a Posora main PC.');
    } finally {
      c.close(force: true);
    }
  }

  /// Trades the 6-digit pairing code for this PC's private token.
  static Future<String> pair(
      String host, int port, String code, String deviceName) async {
    final c = HttpClient()..connectionTimeout = const Duration(seconds: 4);
    try {
      final req = await c
          .postUrl(Uri.parse('http://$host:$port/pair'))
          .timeout(const Duration(seconds: 5));
      req.headers.contentType = ContentType.json;
      req.add(utf8.encode(jsonEncode({'code': code, 'name': deviceName})));
      final res = await req.close().timeout(const Duration(seconds: 8));
      final j = jsonDecode(await utf8.decoder.bind(res).join())
          as Map<String, dynamic>;
      if (j['ok'] != true) {
        throw RemoteDbException(j['error'] as String? ?? 'Pairing failed.');
      }
      return j['token'] as String;
    } on SocketException {
      throw LanOfflineException('Cannot reach $host:$port.');
    } on TimeoutException {
      throw LanOfflineException('No answer from $host:$port.');
    } finally {
      c.close(force: true);
    }
  }

  // ── database calls ────────────────────────────────────────────────────────

  Future<Object?> rpc(Map<String, dynamic> op,
      {Duration timeout = const Duration(seconds: 20)}) async {
    try {
      final req = await _http.postUrl(_uri('/rpc')).timeout(timeout);
      req.headers.contentType = ContentType.json;
      req.headers.set('authorization', 'Bearer $_token');
      req.add(utf8.encode(jsonEncode(encodeVal(op))));
      final res = await req.close().timeout(timeout);
      final body = await utf8.decoder.bind(res).join().timeout(timeout);
      if (res.statusCode == 401) throw LanAuthException();
      final j = jsonDecode(body) as Map<String, dynamic>;
      if (state.value != LanLinkState.connected) _connectEvents();
      if (j['ok'] != true) {
        throw RemoteDbException(j['error'] as String? ?? 'Database error');
      }
      return decodeVal(j['result']);
    } on SocketException {
      _lost();
      throw LanOfflineException();
    } on TimeoutException {
      _lost();
      throw LanOfflineException('The main PC is not answering.');
    } on HttpException {
      _lost();
      throw LanOfflineException();
    }
  }

  // ── live updates ──────────────────────────────────────────────────────────

  Future<void> startEvents() async {
    _stopped = false;
    await _connectEvents();
  }

  Future<void> _connectEvents() async {
    if (_stopped) return;
    try {
      _ws?.close();
    } catch (_) {}
    try {
      final ws = await WebSocket.connect('ws://$_host:$_port/events',
              headers: {'authorization': 'Bearer $_token'})
          .timeout(const Duration(seconds: 5));
      ws.pingInterval = const Duration(seconds: 15);
      _ws = ws;
      final wasDown = state.value != LanLinkState.connected;
      state.value = LanLinkState.connected;
      _retry?.cancel();
      if (wasDown) _refreshEverything();
      ws.listen((msg) {
        try {
          final j = jsonDecode(msg as String) as Map<String, dynamic>;
          if (j['t'] == 'change') {
            for (final t in (j['tables'] as List).cast<String>()) {
              DatabaseHelper.instance.notifyChange(t);
            }
          }
        } catch (_) {}
      }, onDone: _lost, onError: (_) => _lost());
    } catch (_) {
      _lost();
    }
  }

  void _lost() {
    if (_stopped) return;
    state.value = LanLinkState.reconnecting;
    _retry ??= Timer.periodic(const Duration(seconds: 3), (_) {
      if (state.value != LanLinkState.connected) _connectEvents();
    });
  }

  /// After a lost connection comes back, every screen reloads its data.
  void _refreshEverything() {
    for (final t in const [
      'products', 'categories', 'customers', 'sales', 'kata_payments',
      'expenses', 'suppliers', 'purchase_orders', 'settings', 'users',
      'employees', 'bills',
    ]) {
      DatabaseHelper.instance.notifyChange(t);
    }
  }

  void stop() {
    _stopped = true;
    _retry?.cancel();
    _retry = null;
    try {
      _ws?.close();
    } catch (_) {}
  }
}

// ═══════════════════════════════════════════════════════════════════════════
//  RemoteDatabase — behaves like sqflite's Database
// ═══════════════════════════════════════════════════════════════════════════

abstract class _RemoteExecutor {
  String? get txId;

  Future<Object?> _send(Map<String, dynamic> op) {
    if (txId != null) op['tx'] = txId;
    return LanClient.instance.rpc(op);
  }

  List<Map<String, Object?>> _rows(Object? r) => (r as List)
      .map((e) => Map<String, Object?>.from(e as Map))
      .toList();

  Future<void> execute(String sql, [List<Object?>? arguments]) async {
    await _send({'op': 'execute', 'sql': sql, 'args': arguments});
  }

  Future<int> rawInsert(String sql, [List<Object?>? arguments]) async =>
      (await _send({'op': 'rawInsert', 'sql': sql, 'args': arguments}) as num)
          .toInt();

  Future<int> insert(String table, Map<String, Object?> values,
          {String? nullColumnHack, ConflictAlgorithm? conflictAlgorithm}) async =>
      (await _send({
        'op': 'insert',
        'table': table,
        'values': values,
        'nullColumnHack': nullColumnHack,
        'conflict': conflictAlgorithm?.index,
      }) as num)
          .toInt();

  Future<List<Map<String, Object?>>> rawQuery(String sql,
          [List<Object?>? arguments]) async =>
      _rows(await _send({'op': 'rawQuery', 'sql': sql, 'args': arguments}));

  Future<List<Map<String, Object?>>> query(String table,
          {bool? distinct,
          List<String>? columns,
          String? where,
          List<Object?>? whereArgs,
          String? groupBy,
          String? having,
          String? orderBy,
          int? limit,
          int? offset}) async =>
      _rows(await _send({
        'op': 'query',
        'table': table,
        'distinct': distinct,
        'columns': columns,
        'where': where,
        'whereArgs': whereArgs,
        'groupBy': groupBy,
        'having': having,
        'orderBy': orderBy,
        'limit': limit,
        'offset': offset,
      }));

  Future<int> rawUpdate(String sql, [List<Object?>? arguments]) async =>
      (await _send({'op': 'rawUpdate', 'sql': sql, 'args': arguments}) as num)
          .toInt();

  Future<int> update(String table, Map<String, Object?> values,
          {String? where,
          List<Object?>? whereArgs,
          ConflictAlgorithm? conflictAlgorithm}) async =>
      (await _send({
        'op': 'update',
        'table': table,
        'values': values,
        'where': where,
        'whereArgs': whereArgs,
        'conflict': conflictAlgorithm?.index,
      }) as num)
          .toInt();

  Future<int> rawDelete(String sql, [List<Object?>? arguments]) async =>
      (await _send({'op': 'rawDelete', 'sql': sql, 'args': arguments}) as num)
          .toInt();

  Future<int> delete(String table,
          {String? where, List<Object?>? whereArgs}) async =>
      (await _send({
        'op': 'delete',
        'table': table,
        'where': where,
        'whereArgs': whereArgs,
      }) as num)
          .toInt();

  Batch batch() => _RemoteBatch(this);

  Future<List<Object?>> _commitBatch(
      List<Map<String, dynamic>> ops, bool continueOnError) async {
    if (ops.isEmpty) return <Object?>[];
    final r = await _send(
        {'op': 'batch', 'ops': ops, 'continueOnError': continueOnError});
    return (r as List).cast<Object?>();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnsupportedError(
      '${invocation.memberName} is not available when connected to the main PC.');
}

class RemoteDatabase extends _RemoteExecutor implements Database {
  RemoteDatabase._();

  /// Connects to the main PC (checks it is there) and starts live updates.
  static Future<RemoteDatabase> connect(LanConfig cfg) async {
    final info = await LanClient.info(cfg.hostAddress, cfg.hostPort);
    if ((info['proto'] as num?)?.toInt() != lanProtocolVersion) {
      throw LanOfflineException(
          'The main PC runs a different Posora version. Update both PCs to the same version.');
    }
    LanClient.instance.configure(cfg.hostAddress, cfg.hostPort, cfg.token);
    // A cheap authenticated call proves the token is still valid.
    await LanClient.instance.rpc({'op': 'rawQuery', 'sql': 'SELECT 1', 'args': null});
    await LanClient.instance.startEvents();
    return RemoteDatabase._();
  }

  @override
  String? get txId => null;

  @override
  String get path => 'lan://${LanConfig.instance.hostAddress}';

  @override
  bool get isOpen => true;

  @override
  Future<void> close() async => LanClient.instance.stop();

  @override
  Future<T> transaction<T>(Future<T> Function(Transaction txn) action,
      {bool? exclusive}) async {
    final id = await LanClient.instance.rpc({'op': 'tx.begin'},
        timeout: const Duration(seconds: 60)) as String;
    final txn = _RemoteTransaction(id);
    try {
      final result = await action(txn);
      await LanClient.instance.rpc({'op': 'tx.commit', 'tx': id});
      return result;
    } catch (e) {
      try {
        await LanClient.instance.rpc({'op': 'tx.rollback', 'tx': id});
      } catch (_) {/* the main PC rolls back by itself after 25 s */}
      rethrow;
    }
  }
}

class _RemoteTransaction extends _RemoteExecutor implements Transaction {
  _RemoteTransaction(this._id);
  final String _id;

  @override
  String? get txId => _id;
}

class _RemoteBatch implements Batch {
  _RemoteBatch(this._owner);
  final _RemoteExecutor _owner;
  final List<Map<String, dynamic>> _ops = [];

  @override
  int get length => _ops.length;

  @override
  Future<List<Object?>> commit(
          {bool? exclusive, bool? noResult, bool? continueOnError}) =>
      _owner._commitBatch(_ops, continueOnError == true);

  @override
  Future<List<Object?>> apply({bool? noResult, bool? continueOnError}) =>
      commit(noResult: noResult, continueOnError: continueOnError);

  @override
  void execute(String sql, [List<Object?>? arguments]) =>
      _ops.add({'op': 'execute', 'sql': sql, 'args': arguments});

  @override
  void rawInsert(String sql, [List<Object?>? arguments]) =>
      _ops.add({'op': 'rawInsert', 'sql': sql, 'args': arguments});

  @override
  void insert(String table, Map<String, Object?> values,
          {String? nullColumnHack, ConflictAlgorithm? conflictAlgorithm}) =>
      _ops.add({
        'op': 'insert',
        'table': table,
        'values': values,
        'nullColumnHack': nullColumnHack,
        'conflict': conflictAlgorithm?.index,
      });

  @override
  void rawUpdate(String sql, [List<Object?>? arguments]) =>
      _ops.add({'op': 'rawUpdate', 'sql': sql, 'args': arguments});

  @override
  void update(String table, Map<String, Object?> values,
          {String? where,
          List<Object?>? whereArgs,
          ConflictAlgorithm? conflictAlgorithm}) =>
      _ops.add({
        'op': 'update',
        'table': table,
        'values': values,
        'where': where,
        'whereArgs': whereArgs,
        'conflict': conflictAlgorithm?.index,
      });

  @override
  void rawDelete(String sql, [List<Object?>? arguments]) =>
      _ops.add({'op': 'rawDelete', 'sql': sql, 'args': arguments});

  @override
  void delete(String table, {String? where, List<Object?>? whereArgs}) =>
      _ops.add({
        'op': 'delete',
        'table': table,
        'where': where,
        'whereArgs': whereArgs,
      });

  @override
  void rawQuery(String sql, [List<Object?>? arguments]) =>
      _ops.add({'op': 'rawQuery', 'sql': sql, 'args': arguments});

  @override
  void query(String table,
          {bool? distinct,
          List<String>? columns,
          String? where,
          List<Object?>? whereArgs,
          String? groupBy,
          String? having,
          String? orderBy,
          int? limit,
          int? offset}) =>
      _ops.add({
        'op': 'query',
        'table': table,
        'distinct': distinct,
        'columns': columns,
        'where': where,
        'whereArgs': whereArgs,
        'groupBy': groupBy,
        'having': having,
        'orderBy': orderBy,
        'limit': limit,
        'offset': offset,
      });

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName} is not supported.');
}
