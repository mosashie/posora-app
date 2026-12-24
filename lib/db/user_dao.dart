// lib/db/user_dao.dart
// All user-table operations (users, login lookup, super-admin guards).

import 'package:posora/db/database_helper.dart';
import 'package:posora/src/models/user_model.dart';
import 'package:sqflite/sqflite.dart';

class UserDao {
  UserDao._();
  static final UserDao instance = UserDao._();

  Future<Database> get _db => DatabaseHelper.instance.database;

  Future<int> count() async {
    final db = await _db;
    final r = await db.rawQuery('SELECT COUNT(*) AS c FROM users');
    return ((r.first['c'] as num?) ?? 0).toInt();
  }

  Future<List<AppUser>> getAll() async {
    final db = await _db;
    final rows = await db.query('users', orderBy: 'created_at ASC');
    return rows.map(AppUser.fromMap).toList();
  }

  Future<AppUser?> getById(String id) async {
    final db = await _db;
    final rows =
        await db.query('users', where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : AppUser.fromMap(rows.first);
  }

  Future<AppUser?> getByUsername(String username) async {
    final db = await _db;
    final rows = await db.query('users',
        where: 'LOWER(username) = ?',
        whereArgs: [username.toLowerCase()],
        limit: 1);
    return rows.isEmpty ? null : AppUser.fromMap(rows.first);
  }

  Future<List<AppUser>> getSuperAdmins() async {
    final db = await _db;
    final rows = await db.query('users',
        where: 'role = ?', whereArgs: [UserRole.superAdmin.value]);
    return rows.map(AppUser.fromMap).toList();
  }

  Future<int> activeSuperAdminCount() async {
    final db = await _db;
    final r = await db.rawQuery(
        'SELECT COUNT(*) AS c FROM users WHERE role = ? AND is_active = 1',
        [UserRole.superAdmin.value]);
    return ((r.first['c'] as num?) ?? 0).toInt();
  }

  /// true when [username] is free (optionally ignoring one user's own row).
  Future<bool> usernameFree(String username, {String? exceptId}) async {
    final u = await getByUsername(username);
    return u == null || u.id == exceptId;
  }

  Future<void> insert(AppUser u) async {
    final db = await _db;
    await db.insert('users', u.toMap(),
        conflictAlgorithm: ConflictAlgorithm.abort);
  }

  Future<void> update(AppUser u) async {
    final db = await _db;
    await db.update('users', u.toMap(), where: 'id = ?', whereArgs: [u.id]);
  }

  Future<void> delete(String id) async {
    final db = await _db;
    await db.delete('users', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> touchLastLogin(String id) async {
    final db = await _db;
    await db.update(
        'users', {'last_login': DateTime.now().toIso8601String()},
        where: 'id = ?', whereArgs: [id]);
  }

  // ── Sales performance (user details page) ────────────────────────────────

  /// Totals for one user's sales and returns. Returns are the sales rows with
  /// a negative total (see SalesController), so one query covers both.
  Future<UserSalesStats> salesStats(String userId,
      {DateTime? from, DateTime? to}) async {
    final db = await _db;
    final ranged = from != null && to != null;
    final r = await db.rawQuery('''
      SELECT
        COALESCE(SUM(CASE WHEN s.total >= 0 THEN 1 ELSE 0 END), 0)         AS sale_count,
        COALESCE(SUM(CASE WHEN s.total >= 0 THEN s.total ELSE 0 END), 0)   AS sold,
        COALESCE(SUM(CASE WHEN s.total <  0 THEN 1 ELSE 0 END), 0)         AS ret_count,
        COALESCE(SUM(CASE WHEN s.total <  0 THEN -s.total ELSE 0 END), 0)  AS returned,
        COALESCE(SUM(CASE WHEN s.total >= 0 THEN COALESCE(c.qty, 0) ELSE 0 END), 0) AS items,
        COALESCE(SUM(s.total - s.tax_amount - COALESCE(c.cost, 0)), 0)     AS profit
      FROM sales s
      LEFT JOIN (
        SELECT sale_id, SUM(cost_price * quantity) AS cost, SUM(quantity) AS qty
        FROM sale_items GROUP BY sale_id
      ) c ON c.sale_id = s.id
      WHERE s.user_id = ?
      ${ranged ? 'AND s.created_at >= ? AND s.created_at <= ?' : ''}
    ''', [
      userId,
      if (ranged) from.toIso8601String(),
      if (ranged) to.toIso8601String(),
    ]);
    final m = r.first;
    double d(String k) => ((m[k] as num?) ?? 0).toDouble();
    return UserSalesStats(
      saleCount: d('sale_count').toInt(),
      sold: d('sold'),
      returnCount: d('ret_count').toInt(),
      returned: d('returned'),
      items: d('items'),
      profit: d('profit'),
    );
  }

  /// Newest first: this user's sales and returns.
  Future<List<UserSaleRow>> recentSales(String userId,
      {DateTime? from, DateTime? to, int limit = 300}) async {
    final db = await _db;
    final ranged = from != null && to != null;
    final rows = await db.rawQuery('''
      SELECT s.invoice_no, s.total, s.payment_method, s.created_at, s.note,
             COALESCE(c.name, 'Walk-in') AS customer
      FROM sales s
      LEFT JOIN customers c ON c.id = s.customer_id
      WHERE s.user_id = ?
      ${ranged ? 'AND s.created_at >= ? AND s.created_at <= ?' : ''}
      ORDER BY s.created_at DESC
      LIMIT $limit
    ''', [
      userId,
      if (ranged) from.toIso8601String(),
      if (ranged) to.toIso8601String(),
    ]);
    return rows
        .map((m) => UserSaleRow(
              invoiceNo: m['invoice_no'] as String? ?? '',
              total: ((m['total'] as num?) ?? 0).toDouble(),
              method: m['payment_method'] as String? ?? '',
              customer: m['customer'] as String? ?? 'Walk-in',
              note: m['note'] as String? ?? '',
              createdAt: DateTime.tryParse(m['created_at'] as String? ?? '') ??
                  DateTime.now(),
            ))
        .toList();
  }
}

class UserSalesStats {
  final int saleCount;
  final double sold;
  final int returnCount;
  final double returned; // positive number
  final double items;
  final double profit; // net of this user's returns
  const UserSalesStats({
    this.saleCount = 0,
    this.sold = 0,
    this.returnCount = 0,
    this.returned = 0,
    this.items = 0,
    this.profit = 0,
  });

  double get net => sold - returned;
  double get avgSale => saleCount == 0 ? 0 : sold / saleCount;
  double get returnRate => sold <= 0 ? 0 : returned / sold * 100;
}

class UserSaleRow {
  final String invoiceNo;
  final double total; // negative = a return
  final String method;
  final String customer;
  final String note;
  final DateTime createdAt;
  const UserSaleRow({
    required this.invoiceNo,
    required this.total,
    required this.method,
    required this.customer,
    required this.note,
    required this.createdAt,
  });
  bool get isReturn => total < 0;
}
