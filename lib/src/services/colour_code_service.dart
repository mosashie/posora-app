// lib/src/services/colour_code_service.dart
//
// The shop's COLOUR LIST. Every colour has a 2-letter code that goes into the
// barcode (Grey → GY → 12341234-GY-31). The list is used for suggestions
// while typing a colour (product form, stock receiving) and is edited in
// Settings → Barcodes & Labels.
//
// Stored in the database (table app_kv, key colour_codes, JSON name → code)
// so every PC of a shop has the same list. A colour typed once is added to
// the list automatically.

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:sqflite/sqflite.dart' show ConflictAlgorithm;

import 'package:posora/db/database_helper.dart';
import 'package:posora/src/utils/article_barcode.dart';

class ColourEntry {
  final String key; // lower case
  final String name; // shown
  final String code;
  const ColourEntry(this.key, this.name, this.code);
}

class ColourCodeService {
  ColourCodeService._();
  static final ColourCodeService instance = ColourCodeService._();

  static const _key = 'colour_codes';
  static const _seedKey = 'colour_seeded';

  /// Starter list, added once.
  static const _starter = [
    'black', 'white', 'grey', 'brown', 'dark brown', 'tan', 'camel', 'beige',
    'cream', 'skin', 'khaki', 'olive', 'blue', 'navy', 'sky blue', 'red',
    'maroon', 'pink', 'purple', 'green', 'yellow', 'orange', 'golden',
    'silver', 'coffee', 'mustard', 'multi',
  ];

  /// colour (lower case) → code.
  final RxMap<String, String> custom = <String, String>{}.obs;

  bool _listening = false;

  static String norm(String s) =>
      s.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  static String pretty(String key) => key
      .split(' ')
      .map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1))
      .join(' ');

  Future<void> load() async {
    try {
      final db = await DatabaseHelper.instance.database;
      final rows = await db.query('app_kv',
          where: 'key IN (?, ?)',
          whereArgs: [_key, _seedKey],
          columns: ['key', 'value']);
      var seeded = false;
      final map = <String, String>{};
      for (final r in rows) {
        final k = r['key'] as String;
        final v = (r['value'] as String?) ?? '';
        if (k == _seedKey) {
          seeded = v == '1';
        } else if (v.isNotEmpty) {
          final j = jsonDecode(v) as Map<String, dynamic>;
          j.forEach((a, b) => map[a] = b.toString());
        }
      }
      if (!seeded) {
        for (final n in _starter) {
          map.putIfAbsent(n, () => ArticleBarcode.colourCode(n));
        }
        await db.insert('app_kv', {'key': _key, 'value': jsonEncode(map)},
            conflictAlgorithm: ConflictAlgorithm.replace);
        await db.insert('app_kv', {'key': _seedKey, 'value': '1'},
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      custom.assignAll(map);
    } catch (e) {
      debugPrint('[colourcode] load failed: $e');
    }
    if (!_listening) {
      _listening = true;
      DatabaseHelper.instance.onChange.listen((t) {
        if (t == 'app_kv') load();
      });
    }
  }

  /// The list, A → Z.
  List<ColourEntry> get entries {
    final list = custom.entries
        .map((e) => ColourEntry(e.key, pretty(e.key), e.value))
        .toList();
    list.sort((a, b) => a.key.compareTo(b.key));
    return list;
  }

  /// Colours that match what is being typed (all of them when empty).
  List<ColourEntry> suggest(String typed, {int max = 10}) {
    final q = norm(typed);
    final all = entries;
    if (q.isEmpty) return all.take(max).toList();
    final starts = all.where((e) => e.key.startsWith(q)).toList();
    final has = all.where((e) => !e.key.startsWith(q) && e.key.contains(q));
    return [...starts, ...has].take(max).toList();
  }

  String codeFor(String colour) =>
      ArticleBarcode.colourCode(colour, Map<String, String>.from(custom));

  Map<String, String> get snapshot => Map<String, String>.from(custom);

  Future<void> _save() async {
    try {
      final db = await DatabaseHelper.instance.database;
      await db.insert('app_kv', {'key': _key, 'value': jsonEncode(custom)},
          conflictAlgorithm: ConflictAlgorithm.replace);
      DatabaseHelper.instance.notifyChange('app_kv');
    } catch (e) {
      debugPrint('[colourcode] save failed: $e');
    }
  }

  static String _clean(String code) {
    final c = code.trim().toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
    return c.length > 3 ? c.substring(0, 3) : c;
  }

  /// Adds a colour (code made from the name when [code] is empty).
  Future<void> add(String name, {String code = ''}) async {
    final k = norm(name);
    if (k.isEmpty) return;
    var c = _clean(code);
    if (c.isEmpty) c = ArticleBarcode.colourCode(k);
    custom[k] = c;
    await _save();
  }

  Future<void> setCode(String colour, String code) async {
    final k = norm(colour);
    if (k.isEmpty) return;
    final c = _clean(code);
    if (c.isEmpty) return;
    custom[k] = c;
    await _save();
  }

  Future<void> remove(String colour) async {
    custom.remove(norm(colour));
    await _save();
  }

  /// A colour typed on a product / receipt that is not in the list yet.
  Future<void> ensure(String colour) async {
    final k = norm(colour);
    if (k.isEmpty || custom.containsKey(k)) return;
    await add(k);
  }

  /// true when another colour already uses [code] (two colours with the same
  /// code only clash when the article and size are also the same).
  bool codeUsedByOther(String colour, String code) {
    final k = norm(colour);
    final c = _clean(code);
    return custom.entries.any((e) => e.key != k && e.value == c);
  }
}
