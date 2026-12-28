// lib/db/staff_dao.dart
// Employees, salary payments / advances, monthly bills.

import 'package:sqflite/sqflite.dart';

import 'package:posora/db/database_helper.dart';
import 'package:posora/src/models/staff_models.dart';

class StaffDao {
  StaffDao._();
  static final StaffDao instance = StaffDao._();

  Future<Database> get _db => DatabaseHelper.instance.database;

  // ── tables (created on open, so old databases get them too) ──────────────

  static Future<void> ensureTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS employees (
        id TEXT PRIMARY KEY, name TEXT NOT NULL,
        phone TEXT NOT NULL DEFAULT '', role TEXT NOT NULL DEFAULT 'Other',
        monthly_salary REAL NOT NULL DEFAULT 0,
        joined_date TEXT NOT NULL, is_active INTEGER NOT NULL DEFAULT 1,
        commission_pct REAL NOT NULL DEFAULT 0,
        user_id TEXT NOT NULL DEFAULT '', notes TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL, updated_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS staff_payments (
        id TEXT PRIMARY KEY, employee_id TEXT NOT NULL,
        kind TEXT NOT NULL DEFAULT 'salary', month TEXT NOT NULL DEFAULT '',
        base REAL NOT NULL DEFAULT 0, bonus REAL NOT NULL DEFAULT 0,
        commission REAL NOT NULL DEFAULT 0,
        advance_repaid REAL NOT NULL DEFAULT 0,
        amount REAL NOT NULL DEFAULT 0, note TEXT NOT NULL DEFAULT '',
        expense_id TEXT NOT NULL DEFAULT '', created_at TEXT NOT NULL
      )
    ''');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_staff_pay_emp ON staff_payments(employee_id)');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS bill_accounts (
        id TEXT PRIMARY KEY, kind TEXT NOT NULL DEFAULT 'Other',
        name TEXT NOT NULL, provider TEXT NOT NULL DEFAULT '',
        reference_no TEXT NOT NULL DEFAULT '',
        due_day INTEGER NOT NULL DEFAULT 15,
        usual_amount REAL NOT NULL DEFAULT 0,
        is_active INTEGER NOT NULL DEFAULT 1, created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS bill_payments (
        id TEXT PRIMARY KEY, bill_id TEXT NOT NULL,
        month TEXT NOT NULL, amount REAL NOT NULL DEFAULT 0,
        expense_id TEXT NOT NULL DEFAULT '', paid_at TEXT NOT NULL
      )
    ''');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_bill_pay_bill ON bill_payments(bill_id)');
  }

  // ── employees ─────────────────────────────────────────────────────────────

  Future<List<Employee>> employees() async {
    final db = await _db;
    final rows = await db.query('employees', orderBy: 'is_active DESC, name ASC');
    return rows.map(Employee.fromMap).toList();
  }

  Future<void> saveEmployee(Employee e) async {
    final db = await _db;
    await db.insert('employees', e.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
    DatabaseHelper.instance.notifyChange('employees');
  }

  Future<void> deleteEmployee(String id) async {
    final db = await _db;
    await db.delete('staff_payments', where: 'employee_id = ?', whereArgs: [id]);
    await db.delete('employees', where: 'id = ?', whereArgs: [id]);
    DatabaseHelper.instance.notifyChange('employees');
  }

  // ── salary payments / advances ────────────────────────────────────────────

  Future<List<StaffPayment>> payments() async {
    final db = await _db;
    final rows = await db.query('staff_payments', orderBy: 'created_at DESC');
    return rows.map(StaffPayment.fromMap).toList();
  }

  Future<void> savePayment(StaffPayment p) async {
    final db = await _db;
    await db.insert('staff_payments', p.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
    DatabaseHelper.instance.notifyChange('employees');
  }

  Future<void> deletePayment(String id) async {
    final db = await _db;
    await db.delete('staff_payments', where: 'id = ?', whereArgs: [id]);
    DatabaseHelper.instance.notifyChange('employees');
  }

  /// What the person with this Posora login sold in a period (returns he
  /// processed are negative sales and are netted out).
  Future<double> salesBy(String userId, DateTime from, DateTime to) async {
    if (userId.isEmpty) return 0;
    final db = await _db;
    final r = await db.rawQuery('''
      SELECT COALESCE(SUM(total), 0) AS t FROM sales
      WHERE user_id = ? AND created_at >= ? AND created_at <= ?
    ''', [userId, from.toIso8601String(), to.toIso8601String()]);
    return (r.first['t'] as num? ?? 0).toDouble();
  }

  // ── bills ─────────────────────────────────────────────────────────────────

  Future<List<BillAccount>> bills() async {
    final db = await _db;
    final rows =
        await db.query('bill_accounts', orderBy: 'is_active DESC, kind, name');
    return rows.map(BillAccount.fromMap).toList();
  }

  Future<void> saveBill(BillAccount b) async {
    final db = await _db;
    await db.insert('bill_accounts', b.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
    DatabaseHelper.instance.notifyChange('bills');
  }

  Future<void> deleteBill(String id) async {
    final db = await _db;
    await db.delete('bill_payments', where: 'bill_id = ?', whereArgs: [id]);
    await db.delete('bill_accounts', where: 'id = ?', whereArgs: [id]);
    DatabaseHelper.instance.notifyChange('bills');
  }

  Future<List<BillPayment>> billPayments() async {
    final db = await _db;
    final rows = await db.query('bill_payments', orderBy: 'paid_at DESC');
    return rows.map(BillPayment.fromMap).toList();
  }

  Future<void> saveBillPayment(BillPayment p) async {
    final db = await _db;
    await db.insert('bill_payments', p.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
    DatabaseHelper.instance.notifyChange('bills');
  }

  Future<void> deleteBillPayment(String id) async {
    final db = await _db;
    await db.delete('bill_payments', where: 'id = ?', whereArgs: [id]);
    DatabaseHelper.instance.notifyChange('bills');
  }
}
