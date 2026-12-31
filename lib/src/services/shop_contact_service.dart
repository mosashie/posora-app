// lib/src/services/shop_contact_service.dart
//
// The shop's SECOND phone number (optional). The first number is the normal
// "Phone" field of the business profile; this one is saved next to it in the
// database (table app_kv), so every PC of the shop prints the same two
// numbers at the top of the receipt.

import 'package:get/get.dart';
import 'package:sqflite/sqflite.dart' show ConflictAlgorithm;

import 'package:posora/db/database_helper.dart';

class ShopContactService {
  ShopContactService._();
  static final ShopContactService instance = ShopContactService._();

  static const _key = 'shop_phone2';

  /// Second number, '' when not set.
  final RxString phone2 = ''.obs;

  Future<void> load() async {
    try {
      final db = await DatabaseHelper.instance.database;
      final rows = await db.query('app_kv',
          columns: ['value'], where: 'key = ?', whereArgs: [_key], limit: 1);
      phone2.value =
          rows.isEmpty ? '' : ((rows.first['value'] as String?) ?? '').trim();
    } catch (_) {/* keep what we have */}
  }

  Future<void> save(String value) async {
    final v = value.trim();
    final db = await DatabaseHelper.instance.database;
    await db.insert('app_kv', {'key': _key, 'value': v},
        conflictAlgorithm: ConflictAlgorithm.replace);
    phone2.value = v;
  }

  /// Both numbers that are filled in, first one first.
  List<String> numbers(String phone1) => [
        phone1.trim(),
        phone2.value.trim(),
      ].where((e) => e.isNotEmpty).toList();
}
