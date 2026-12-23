// lib/src/data/database/supplier_dao.dart
// All supplier DB operations — isolated so nothing else is touched.

import 'package:sqflite/sqflite.dart';
import 'package:posora/src/models/supplier_models.dart';

class SupplierDao {
  final Database db;
  SupplierDao(this.db);

  // ── Suppliers ─────────────────────────────────────────────────────────────

  Future<List<SupplierModel>> getAll({bool activeOnly = false}) async {
    final rows = await db.query(
      'suppliers',
      where: activeOnly ? 'is_active = 1' : null,
      orderBy: 'name ASC',
    );
    return rows.map(SupplierModel.fromMap).toList();
  }

  Future<void> save(SupplierModel s) async {
    await db.insert('suppliers', s.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> update(SupplierModel s) async {
    await db.update('suppliers', s.toMap(), where: 'id = ?', whereArgs: [s.id]);
  }

  Future<void> delete(String id) async {
    await db.delete('suppliers', where: 'id = ?', whereArgs: [id]);
    await db
        .delete('supplier_payments', where: 'supplier_id = ?', whereArgs: [id]);
  }

  // ── Transactions ──────────────────────────────────────────────────────────

  Future<List<SupplierPaymentModel>> getTransactions(String supplierId) async {
    final rows = await db.query(
      'supplier_payments',
      where: 'supplier_id = ?',
      whereArgs: [supplierId],
      orderBy: 'created_at DESC',
    );
    return rows.map(SupplierPaymentModel.fromMap).toList();
  }

  /// Record a bill (we owe more) — increases balance
  Future<void> addBill({
    required String id,
    required String supplierId,
    required double amount,
    required String reference,
    required String note,
    required DateTime createdAt,
  }) async {
    final txn = SupplierPaymentModel(
      id: id,
      supplierId: supplierId,
      amount: amount,
      type: SupplierTxnType.bill,
      paymentMethod: '',
      reference: reference,
      note: note,
      createdAt: createdAt,
    );
    await db.insert('supplier_payments', txn.toMap());
    // Update supplier balance + totalBilled
    await db.rawUpdate('''
      UPDATE suppliers
      SET balance      = balance + ?,
          total_billed = total_billed + ?,
          updated_at   = ?
      WHERE id = ?
    ''', [amount, amount, DateTime.now().toIso8601String(), supplierId]);
  }

  /// Record a payment (we paid them) — decreases balance
  Future<void> addPayment({
    required String id,
    required String supplierId,
    required double amount,
    required String paymentMethod,
    required String reference,
    required String note,
    required DateTime createdAt,
  }) async {
    final txn = SupplierPaymentModel(
      id: id,
      supplierId: supplierId,
      amount: amount,
      type: SupplierTxnType.payment,
      paymentMethod: paymentMethod,
      reference: reference,
      note: note,
      createdAt: createdAt,
    );
    await db.insert('supplier_payments', txn.toMap());
    // Update supplier balance + totalPaid
    await db.rawUpdate('''
      UPDATE suppliers
      SET balance    = balance - ?,
          total_paid = total_paid + ?,
          updated_at = ?
      WHERE id = ?
    ''', [amount, amount, DateTime.now().toIso8601String(), supplierId]);
  }
}

// Extension for product_suppliers many-to-many
extension SupplierDaoProducts on SupplierDao {
  /// Link a product to a supplier with optional cost price
  Future<void> linkProduct({
    required String productId,
    required String supplierId,
    double costPrice = 0,
    bool isPrimary = false,
  }) async {
    await db.insert(
        'product_suppliers',
        {
          'product_id': productId,
          'supplier_id': supplierId,
          'cost_price': costPrice,
          'is_primary': isPrimary ? 1 : 0,
          'created_at': DateTime.now().toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// Unlink a product from a supplier
  Future<void> unlinkProduct(String productId, String supplierId) async {
    await db.delete('product_suppliers',
        where: 'product_id = ? AND supplier_id = ?',
        whereArgs: [productId, supplierId]);
  }

  /// Get all supplier_ids for a product
  Future<List<String>> getSupplierIdsForProduct(String productId) async {
    final rows = await db.query('product_suppliers',
        columns: ['supplier_id'],
        where: 'product_id = ?',
        whereArgs: [productId]);
    return rows.map((r) => r['supplier_id'] as String).toList();
  }

  /// Get all product_ids for a supplier
  Future<List<Map<String, dynamic>>> getProductsForSupplier(
      String supplierId) async {
    // Join with products table to get full product info
    return db.rawQuery('''
      SELECT p.*, ps.cost_price as supplier_cost, ps.is_primary
      FROM products p
      JOIN product_suppliers ps ON p.id = ps.product_id
      WHERE ps.supplier_id = ?
      ORDER BY p.name ASC
    ''', [supplierId]);
  }

  /// Set primary supplier for a product
  Future<void> setPrimarySupplier(String productId, String supplierId) async {
    // Clear all primary flags for this product first
    await db.update('product_suppliers', {'is_primary': 0},
        where: 'product_id = ?', whereArgs: [productId]);
    // Set this one as primary
    await db.update('product_suppliers', {'is_primary': 1},
        where: 'product_id = ? AND supplier_id = ?',
        whereArgs: [productId, supplierId]);
  }
}
