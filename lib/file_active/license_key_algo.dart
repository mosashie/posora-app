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
// No device ID, no MAC, no shop name: the key only proves "Mellitron Tech
// issued this, for this plan". The app remembers every key it has already
// accepted, so the same key cannot be typed in twice on one install.
//
// ⚠️ A key is NOT locked to one PC any more — if a shop owner shares a key
// with another shop, it will work there too (once per install). That is the
// trade-off of removing the device check. Since you issue each key by hand,
// this is easy to police: note the key + shop when you send it.
//
// ⚠️ `_secret` is compiled into the .exe. Change it ONCE before you ship,
// then never change it again (all previously issued keys depend on it).

import 'dart:convert';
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
  // ⚠️ Change before shipping, then NEVER change again.
  static const _secret = 'MellitronTech-Posora-2026-CHANGE-THIS-SECRET';

  static String _message(LicensePlan plan, String yymmdd, String serial) =>
      'MellitronTech|${plan.code}|$yymmdd|$serial';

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
    DateTime? date,
  }) {
    final yymmdd = _yymmdd(date ?? DateTime.now());
    final sig = _sign(_message(plan, yymmdd, serial));
    return '${plan.code}-$yymmdd-$serial-$sig';
  }

  /// Returns the parsed key if (and only if) the signature is valid.
  static ParsedKey? parse(String key) {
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

    if (_sign(_message(plan, yymmdd, serial)) != sig) return null;
    return ParsedKey(plan: plan, issuedOn: yymmdd, serial: serial, sig: sig);
  }
}
