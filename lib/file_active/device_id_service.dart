// lib/src/services/device_id_service.dart
//
// Produces a stable, tamper-resistant Device ID for this Windows machine by
// combining a few identifiers and hashing them together — no single value
// is trusted alone (a plain MachineGuid could be spoofed, but reproducing
// the exact combination is a much higher bar).
//
// No extra pub packages needed: reads the registry via the built-in
// `reg.exe` (avoids depending on win32_registry, which recently had a
// breaking API rewrite) and reads CPU/computer name from the environment.

import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';

class DeviceIdService {
  DeviceIdService._();
  static final DeviceIdService instance = DeviceIdService._();

  String? _cached;

  /// Returns a readable, copy-able Device ID like `9F3C-1A2B-77E0-45D1`.
  /// Stable across app reinstalls (as long as Windows itself isn't
  /// reinstalled) since it's derived from OS + hardware identifiers, not
  /// anything the app itself stores.
  Future<String> getDeviceId() async {
    if (_cached != null) return _cached!;

    final parts = <String>[];

    final machineGuid = await _readMachineGuid();
    if (machineGuid.isNotEmpty) parts.add(machineGuid);

    final procId = Platform.environment['PROCESSOR_IDENTIFIER'] ?? '';
    if (procId.isNotEmpty) parts.add(procId);

    final compName = Platform.environment['COMPUTERNAME'] ?? '';
    if (compName.isNotEmpty) parts.add(compName);

    // Never return an empty/unstable ID even if every lookup above failed —
    // extremely unlikely, but a hard fallback beats a crash on activation.
    if (parts.isEmpty) {
      parts.add('fallback-${Platform.operatingSystemVersion}');
    }

    final raw = parts.join('|');
    final fullHash = sha256.convert(utf8.encode(raw)).toString().toUpperCase();

    // Truncate to 16 hex chars (64 bits) — still astronomically
    // collision-resistant for a handful of shop devices, but short enough
    // to read aloud or paste into a WhatsApp message without errors.
    final short = fullHash.substring(0, 16);
    final grouped = [
      for (var i = 0; i < short.length; i += 4) short.substring(i, i + 4),
    ].join('-');

    _cached = grouped;
    return grouped;
  }

  Future<String> _readMachineGuid() async {
    try {
      final result = await Process.run('reg', [
        'query',
        r'HKLM\SOFTWARE\Microsoft\Cryptography',
        '/v',
        'MachineGuid',
      ]);
      if (result.exitCode == 0) {
        final out = result.stdout.toString();
        final match =
            RegExp(r'MachineGuid\s+REG_SZ\s+([0-9a-fA-F-]+)').firstMatch(out);
        return match?.group(1)?.trim() ?? '';
      }
    } catch (_) {
      // No admin rights, running in a locked-down environment, etc. — the
      // other two identifiers still give us a usable (if slightly weaker)
      // combined hash.
    }
    return '';
  }
}
