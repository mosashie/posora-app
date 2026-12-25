// lib/lan/lan_config.dart
//
// How THIS PC takes part in a shop network. Kept in a small JSON file next to
// the app (not in the database, because a client PC must know where the main
// PC is BEFORE it can open any database).
//
//   standalone — the normal single-PC Posora (default, nothing changes)
//   host       — the MAIN PC: owns the only database, lets other PCs connect
//   client     — an extra PC: has no database of its own, uses the main PC's

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

enum LanMode { standalone, host, client }

/// One extra PC the main PC has agreed to talk to.
class PairedDevice {
  final String id;
  final String name;
  final String tokenHash; // sha256 of the token — the token itself is never kept
  final DateTime pairedAt;
  const PairedDevice({
    required this.id,
    required this.name,
    required this.tokenHash,
    required this.pairedAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'tokenHash': tokenHash,
        'pairedAt': pairedAt.toIso8601String(),
      };

  factory PairedDevice.fromJson(Map<String, dynamic> j) => PairedDevice(
        id: j['id'] as String,
        name: j['name'] as String? ?? 'PC',
        tokenHash: j['tokenHash'] as String? ?? '',
        pairedAt: DateTime.tryParse(j['pairedAt'] as String? ?? '') ??
            DateTime.now(),
      );
}

class LanConfig {
  LanConfig._();
  static final LanConfig instance = LanConfig._();

  static const int defaultPort = 8765;
  static const int discoveryPort = 8766;

  LanMode mode = LanMode.standalone;

  // host
  int port = defaultPort;
  String pairingCode = '';
  final List<PairedDevice> devices = [];

  // client
  String hostAddress = '';
  int hostPort = defaultPort;
  String token = '';
  String deviceName = '';

  /// Changes whenever devices / mode change (the settings screen listens).
  final ValueNotifier<int> revision = ValueNotifier(0);

  bool get isHost => mode == LanMode.host;
  bool get isClient => mode == LanMode.client;
  bool get isStandalone => mode == LanMode.standalone;

  Future<File> _file() async {
    final dir = await getApplicationSupportDirectory();
    await dir.create(recursive: true);
    return File(p.join(dir.path, 'lan_config.json'));
  }

  Future<void> load() async {
    try {
      final f = await _file();
      if (!await f.exists()) return;
      final j = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      mode = LanMode.values.firstWhere((m) => m.name == j['mode'],
          orElse: () => LanMode.standalone);
      port = (j['port'] as num?)?.toInt() ?? defaultPort;
      pairingCode = j['pairingCode'] as String? ?? '';
      devices
        ..clear()
        ..addAll(((j['devices'] as List?) ?? [])
            .map((d) => PairedDevice.fromJson(d as Map<String, dynamic>)));
      hostAddress = j['hostAddress'] as String? ?? '';
      hostPort = (j['hostPort'] as num?)?.toInt() ?? defaultPort;
      token = j['token'] as String? ?? '';
      deviceName = j['deviceName'] as String? ?? '';
    } catch (e) {
      debugPrint('[LAN] could not read config: $e');
    }
  }

  Future<void> save() async {
    final f = await _file();
    await f.writeAsString(const JsonEncoder.withIndent('  ').convert({
      'mode': mode.name,
      'port': port,
      'pairingCode': pairingCode,
      'devices': devices.map((d) => d.toJson()).toList(),
      'hostAddress': hostAddress,
      'hostPort': hostPort,
      'token': token,
      'deviceName': deviceName,
    }));
    revision.value++;
  }

  // ── host helpers ──────────────────────────────────────────────────────────

  static String newPairingCode() {
    final r = Random.secure();
    return (100000 + r.nextInt(900000)).toString();
  }

  static String newToken() {
    final r = Random.secure();
    final bytes = List<int>.generate(24, (_) => r.nextInt(256));
    return base64UrlEncode(bytes).replaceAll('=', '');
  }

  static String hashToken(String token) =>
      sha256.convert(utf8.encode(token)).toString();

  PairedDevice? deviceForToken(String? token) {
    if (token == null || token.isEmpty) return null;
    final h = hashToken(token);
    for (final d in devices) {
      if (d.tokenHash == h) return d;
    }
    return null;
  }

  Future<void> becomeHost() async {
    mode = LanMode.host;
    if (pairingCode.isEmpty) pairingCode = newPairingCode();
    await save();
  }

  Future<void> becomeStandalone() async {
    mode = LanMode.standalone;
    token = '';
    hostAddress = '';
    await save();
  }

  Future<void> becomeClient({
    required String address,
    required int port,
    required String token,
    required String deviceName,
  }) async {
    mode = LanMode.client;
    hostAddress = address;
    hostPort = port;
    this.token = token;
    this.deviceName = deviceName;
    await save();
  }

  Future<void> regeneratePairingCode() async {
    pairingCode = newPairingCode();
    await save();
  }

  Future<void> removeDevice(String id) async {
    devices.removeWhere((d) => d.id == id);
    await save();
  }

  /// IPv4 addresses of this PC on the local network (what to type on a client).
  static Future<List<String>> localAddresses() async {
    try {
      final ifs = await NetworkInterface.list(
          type: InternetAddressType.IPv4, includeLoopback: false);
      return [
        for (final i in ifs)
          for (final a in i.addresses)
            if (!a.address.startsWith('169.254.')) a.address
      ];
    } catch (_) {
      return const [];
    }
  }
}
