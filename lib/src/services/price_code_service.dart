// lib/src/services/price_code_service.dart
//
// "Price code": the cost (purchase) price written in a private code, so the
// cashier and the shop owner can read it on the POS screen while a customer
// standing nearby cannot.
//
// Every digit 0-9 is replaced by one letter or symbol that the Super Admin
// chooses in Settings. With the default BLACKHORSE-style key:
//
//     digits   1 2 3 4 5 6 7 8 9 0
//     code     B L A C K H O R S E
//
//     1500  ->  BKEE        25000 -> LKEEE        250 -> LKE
//
// The code is worked out from the cost each time it is shown. Nothing is
// stored on the products, so changing the key changes every card at once.
// Amounts are rounded to whole rupees.
//
// The key lives in the database (table app_kv) so every PC of a shop shows
// the same code.


import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:sqflite/sqflite.dart' show ConflictAlgorithm;

import 'package:posora/db/database_helper.dart';

class PriceCodeService {
  PriceCodeService._();
  static final PriceCodeService instance = PriceCodeService._();

  static const _key = 'price_code_digits';

  /// Default key: B L A C K H O R S E  for 1 2 3 4 5 6 7 8 9 0.
  static const List<String> defaultDigits = [
    'E', // 0
    'B', // 1
    'L', // 2
    'A', // 3
    'C', // 4
    'K', // 5
    'H', // 6
    'O', // 7
    'R', // 8
    'S', // 9
  ];

  /// What each digit 0..9 turns into. Screens that call [encode] inside an
  /// Obx rebuild by themselves when this changes.
  final RxList<String> digits = List<String>.from(defaultDigits).obs;

  /// Turned off = the real cost is shown in quiet gray instead of the code.
  final RxBool enabled = true.obs;

  bool _listening = false;

  Future<void> load() async {
    try {
      final db = await DatabaseHelper.instance.database;
      final rows = await db.query('app_kv',
          where: 'key IN (?, ?)',
          whereArgs: [_key, '${_key}_on'],
          columns: ['key', 'value']);
      for (final r in rows) {
        final k = r['key'] as String;
        final v = (r['value'] as String?) ?? '';
        if (k == _key) {
          final list = parse(v);
          if (list != null) digits.assignAll(list);
        } else {
          enabled.value = v != '0';
        }
      }
    } catch (e) {
      debugPrint('[pricecode] load failed: $e');
    }
    // Never stay with a broken key.
    if (digits.length != 10) digits.assignAll(List<String>.from(defaultDigits));
    // Another PC changed the key → reload.
    if (!_listening) {
      _listening = true;
      DatabaseHelper.instance.onChange.listen((t) {
        if (t == 'app_kv') load();
      });
    }
  }

  /// "BLACKHORSE-like" text of 10 characters -> list, or null when invalid.
  /// Stored as the 10 characters for digits 0..9, in order.
  static List<String>? parse(String v) {
    final chars = v.runes.map(String.fromCharCode).toList();
    if (chars.length != 10) return null;
    return chars;
  }

  /// null when the key is fine, otherwise a message to show the user.
  static String? validate(List<String> d) {
    if (d.length != 10) return 'All 10 digits need a letter or symbol.';
    for (var i = 0; i < 10; i++) {
      final c = d[i].trim();
      if (c.isEmpty) return 'Digit $i has no letter. Fill every box.';
      if (c.runes.length != 1) return 'Digit $i: use exactly one character.';
      if (RegExp(r'[0-9]').hasMatch(c)) {
        return 'Digit $i: a number cannot be used as its own code.';
      }
    }
    final seen = <String>{};
    for (var i = 0; i < 10; i++) {
      final c = d[i].trim().toUpperCase();
      if (!seen.add(c)) {
        return '"$c" is used twice. Each digit needs its own letter.';
      }
    }
    return null;
  }

  /// Saves a new key. Returns null on success, otherwise a message.
  Future<String?> save(List<String> d) async {
    final clean = d.map((e) => e.trim().toUpperCase()).toList();
    final err = validate(clean);
    if (err != null) return err;
    try {
      final db = await DatabaseHelper.instance.database;
      await db.insert('app_kv', {'key': _key, 'value': clean.join()},
          conflictAlgorithm: ConflictAlgorithm.replace);
      DatabaseHelper.instance.notifyChange('app_kv');
      digits.assignAll(clean);
      return null;
    } catch (e) {
      return 'Could not save: $e';
    }
  }

  Future<void> setEnabled(bool on) async {
    try {
      final db = await DatabaseHelper.instance.database;
      await db.insert('app_kv', {'key': '${_key}_on', 'value': on ? '1' : '0'},
          conflictAlgorithm: ConflictAlgorithm.replace);
      DatabaseHelper.instance.notifyChange('app_kv');
      enabled.value = on;
    } catch (e) {
      debugPrint('[pricecode] setEnabled failed: $e');
    }
  }

  Future<void> resetToDefault() async {
    await save(defaultDigits);
  }

  /// What the POS shows for a cost price: the private code when the feature
  /// is ON, the real cost (whole rupees) when it is OFF. Empty for 0.
  /// The screens draw the real cost in a quiet gray (see CostText).
  String costText(double amount) {
    if (enabled.value) return encodeWith(digits, amount);
    if (amount.isNaN || amount.isInfinite) return '';
    final whole = amount.round();
    return whole <= 0 ? '' : whole.toString();
  }

  /// Whole-rupee amount written in code. Empty when off or the amount is 0.
  String encode(double amount) {
    if (!enabled.value) return '';
    return encodeWith(digits, amount);
  }

  /// Pure function (used by [encode] and by the settings preview/tests).
  static String encodeWith(List<String> d, double amount) {
    if (d.length != 10) return '';
    if (amount.isNaN || amount.isInfinite) return '';
    final whole = amount.abs().round();
    if (whole == 0) return '';
    final text = whole.toString();
    final b = StringBuffer(amount < 0 ? '-' : '');
    for (final ch in text.split('')) {
      b.write(d[int.parse(ch)]);
    }
    return b.toString();
  }
}
