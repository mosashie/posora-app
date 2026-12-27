// lib/file_active/license_key_algo.dart
//
// The ONE algorithm shared between:
//   1. The app      (verifies a key the shop owner types in — fully offline)
//   2. tool/keygen.dart (the script YOU run in the terminal to make a key)
//
// keygen.dart imports THIS file, so generation and verification can never
// drift apart. Keep this file free of Flutter imports so `dart run` works.
//
// Key format:   PLAN-YYMMDD-SSSS-XXXXXXXX      e.g.  3M-261223-4821-9F3A7C21
//   PLAN      = 3M | 6M | 1Y   (decides how many days the key grants)
//   YYMMDD    = date you generated the key (informational / uniqueness)
//   SSSS      = random 4-digit serial (makes every key unique)
//   XXXXXXXX  = first 8 hex chars of HMAC-SHA256(secret, message)
//
// STORE ID: every install creates a random Store ID the first time it runs
// (e.g. K7M2P-9QX4D). It is NOT read from the hardware/MAC — it is just a
// random label stored in the app's own database. The Store ID is mixed into
// the signature, so a key made for one store does NOT work in another.
// Flow: shop owner sends you the Store ID shown on the key screen →
// you run keygen with that ID → you send the key back.
//
// (If the app's database is wiped / reinstalled from scratch, the shop gets
// a NEW Store ID and needs a new key. Later, when stores get cloud accounts,
// the account ID replaces this.)
//
// ⚠️ `_secret` is compiled into the .exe. Change it ONCE before you ship,
// then never change it again (all previously issued keys depend on it).

import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';

enum LicensePlan {
  threeMonths('3M', '3 Months', 90),
  sixMonths('6M', '6 Months', 180),
  oneYear('1Y', '1 Year', 365);

  final String code;
  final String label;
  final int days;
  const LicensePlan(this.code, this.label, this.days);

  static LicensePlan? fromCode(String? code) {
    if (code == null) return null;
    for (final p in LicensePlan.values) {
      if (p.code == code.toUpperCase()) return p;
    }
    return null;
  }
}

/// A key that passed signature verification.
class ParsedKey {
  final LicensePlan plan;
  final String issuedOn; // YYMMDD
  final String serial;
  final String sig; // the 8-hex signature — unique id used for "already used"
  const ParsedKey({
    required this.plan,
    required this.issuedOn,
    required this.serial,
    required this.sig,
  });
}

class LicenseKeyAlgo {
  // The real secret is NOT in the code. It comes from the build:
  //   flutter build windows --dart-define=POSORA_SECRET=<your secret>
  //   dart run -DPOSORA_SECRET=<your secret> tool/keygen.dart 3m K7M2P-9QX4D
  // (GitHub passes it from the repository secret POSORA_SECRET.)
  // Without it the placeholder below is used — fine for testing on your Mac,
  // but keys made that way will NOT work in the shop's installed app.
  // Choose the secret once, then NEVER change it.
  static const _secret = String.fromEnvironment('POSORA_SECRET',
      defaultValue: 'MellitronTech-Posora-2026-CHANGE-THIS-SECRET');

  // ── Store ID helpers ────────────────────────────────────────────────────
  // Alphabet without 0/O/1/I/L so it is easy to read out over the phone.
  static const _idChars = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';

  /// Creates a new random Store ID, e.g. "K7M2P-9QX4D".
  static String newStoreId() {
    final r = Random.secure();
    final raw =
        List.generate(10, (_) => _idChars[r.nextInt(_idChars.length)]).join();
    return formatStoreId(raw);
  }

  /// Uppercase, letters+digits only (so dashes/spaces typed by a human or
  /// pasted in WhatsApp don't matter).
  static String normalizeStoreId(String s) =>
      s.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');

  /// "K7M2P9QX4D" → "K7M2P-9QX4D"
  static String formatStoreId(String s) {
    final n = normalizeStoreId(s);
    return n.length == 10 ? '${n.substring(0, 5)}-${n.substring(5)}' : n;
  }

  static String _message(
          LicensePlan plan, String yymmdd, String serial, String storeId) =>
      'MellitronTech|${plan.code}|$yymmdd|$serial|${normalizeStoreId(storeId)}';

  static String _sign(String message) {
    final mac = Hmac(sha256, utf8.encode(_secret));
    return mac
        .convert(utf8.encode(message))
        .toString()
        .toUpperCase()
        .substring(0, 8);
  }

  static String _yymmdd(DateTime d) =>
      (d.year % 100).toString().padLeft(2, '0') +
      d.month.toString().padLeft(2, '0') +
      d.day.toString().padLeft(2, '0');

  /// Used by tool/keygen.dart only — never call from inside the shipped app.
  static String generate({
    required LicensePlan plan,
    required String serial, // exactly 4 digits
    required String storeId, // the shop's Store ID, shown on its key screen
    DateTime? date,
  }) {
    final yymmdd = _yymmdd(date ?? DateTime.now());
    final sig = _sign(_message(plan, yymmdd, serial, storeId));
    return '${plan.code}-$yymmdd-$serial-$sig';
  }

  /// Returns the parsed key if (and only if) the signature is valid FOR THIS
  /// STORE ID.
  static ParsedKey? parse(String key, {required String storeId}) {
    final cleaned = key.trim().toUpperCase().replaceAll(RegExp(r'\s'), '');
    final p = cleaned.split('-');
    if (p.length != 4) return null;

    final plan = LicensePlan.fromCode(p[0]);
    if (plan == null) return null;

    final yymmdd = p[1];
    final serial = p[2];
    final sig = p[3];
    if (yymmdd.length != 6 || int.tryParse(yymmdd) == null) return null;
    if (serial.length != 4 || int.tryParse(serial) == null) return null;
    if (sig.length != 8) return null;

    if (_sign(_message(plan, yymmdd, serial, storeId)) != sig) return null;
    return ParsedKey(plan: plan, issuedOn: yymmdd, serial: serial, sig: sig);
  }
}
