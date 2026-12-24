// lib/src/services/password_service.dart
//
// Password safety, offline:
//   • never store the password — only a salted PBKDF2-HMAC-SHA256 hash
//   • every user has their own random salt
//   • recovery codes are stored hashed too

import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

class PasswordService {
  PasswordService._();

  static const int _iterations = 20000;

  static String newSalt() {
    final r = Random.secure();
    return base64Encode(List<int>.generate(16, (_) => r.nextInt(256)));
  }

  /// PBKDF2-HMAC-SHA256, one 32-byte block.
  static String hash(String password, String saltB64,
      {int iterations = _iterations}) {
    final hmac = Hmac(sha256, utf8.encode(password));
    final salt = base64Decode(saltB64);
    var u = hmac.convert([...salt, 0, 0, 0, 1]).bytes;
    final t = List<int>.from(u);
    for (var i = 1; i < iterations; i++) {
      u = hmac.convert(u).bytes;
      for (var j = 0; j < t.length; j++) {
        t[j] ^= u[j];
      }
    }
    return base64Encode(t);
  }

  static bool verify(String password, String saltB64, String expectedHash) {
    if (saltB64.isEmpty || expectedHash.isEmpty) return false;
    return _constantTimeEquals(hash(password, saltB64), expectedHash);
  }

  static bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }

  // ── Recovery code ─────────────────────────────────────────────────────────
  // Shown ONCE when the Super Admin is created. If the password is forgotten,
  // the code resets it. No 0/O/1/I/L so it is easy to read and write down.

  static const _codeAlphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';

  static String newRecoveryCode() {
    final r = Random.secure();
    String chunk() => List.generate(
        4, (_) => _codeAlphabet[r.nextInt(_codeAlphabet.length)]).join();
    return '${chunk()}-${chunk()}-${chunk()}-${chunk()}';
  }

  /// "abcd efgh-..." → "ABCDEFGH…" so typing style never matters.
  static String normalizeCode(String raw) =>
      raw.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');

  static String hashRecovery(String code, String saltB64) =>
      hash(normalizeCode(code), saltB64, iterations: 5000);

  static bool verifyRecovery(String code, String saltB64, String expected) {
    if (saltB64.isEmpty || expected.isEmpty) return false;
    return _constantTimeEquals(hashRecovery(code, saltB64), expected);
  }

  // ── Input rules ───────────────────────────────────────────────────────────

  static String normalizeUsername(String raw) => raw.trim().toLowerCase();

  static String? validateUsername(String raw) {
    final u = normalizeUsername(raw);
    if (u.length < 3) return 'Username needs at least 3 characters';
    if (u.length > 30) return 'Username is too long';
    if (!RegExp(r'^[a-z0-9._-]+$').hasMatch(u)) {
      return 'Use only letters, numbers, dot, dash or underscore';
    }
    return null;
  }

  static String? validatePassword(String p) {
    if (p.length < 6) return 'Password needs at least 6 characters';
    return null;
  }
}
