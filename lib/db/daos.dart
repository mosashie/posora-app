// lib/src/data/database/daos.dart
// Data Access Objects — one per table, all async, typed.

import 'package:posora/src/models/app_models.dart';
import 'package:sqflite/sqflite.dart';

import 'barcode_dao.dart';
import 'database_helper.dart';

// ─── Helpers ─────────────────────────────────────────────────────────────────

Future<Database> get _db => DatabaseHelper.instance.database;

// ═══════════════════════════════════════════════════════════════════════════════
//  CategoryDao
// ═══════════════════════════════════════════════════════════════════════════════

class CategoryDao {
  CategoryDao._();
  static final CategoryDao instance = CategoryDao._();

  Future<List<CategoryModel>> getAll() async {
    final db = await _db;
    final rows = await db.query('categories', orderBy: 'name ASC');
    return rows.map(CategoryModel.fromMap).toList();
  }

  Future<CategoryModel?> getById(String id) async {
    final db = await _db;
    final rows = await db.query('categories',
        where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : CategoryModel.fromMap(rows.first);
  }

  Future<void> insert(CategoryModel cat) async {
    final db = await _db;
    await db.insert('categories', cat.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> update(CategoryModel cat) async {
    final db = await _db;
    await db.update('categories', cat.toMap(),
        where: 'id = ?', whereArgs: [cat.id]);
  }

  Future<void> delete(String id) async {
    final db = await _db;
    await db.delete('categories', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> count() async {
    final db = await _db;
    final res = await db.rawQuery('SELECT COUNT(*) as c FROM categories');
    return Sqflite.firstIntValue(res) ?? 0;
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  ProductDao
// ═══════════════════════════════════════════════════════════════════════════════

class ProductDao {
  ProductDao._();
  static final ProductDao instance = ProductDao._();

  Future<List<ProductModel>> getAll({bool activeOnly = false}) async {
    final db = await _db;
    final where = activeOnly ? 'is_active = 1' : null;
    final rows = await db.query('products', where: where, orderBy: 'name ASC');
    return rows.map(ProductModel.fromMap).toList();
  }

  Future<List<ProductModel>> getByCategory(String categoryId) async {
    final db = await _db;
    final rows = await db.query('products',
        where: 'category_id = ?', whereArgs: [categoryId], orderBy: 'name ASC');
    return rows.map(ProductModel.fromMap).toList();
  }

  Future<ProductModel?> getById(String id) async {
    final db = await _db;
    final rows =
        await db.query('products', where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : ProductModel.fromMap(rows.first);
  }

  Future<ProductModel?> getByBarcode(String barcode) async {
    if (barcode.isEmpty) return null;
    final db = await _db;
    final rows = await db.query('products',
        where: 'barcode = ?', whereArgs: [barcode], limit: 1);
    return rows.isEmpty ? null : ProductModel.fromMap(rows.first);
  }

  Future<List<ProductModel>> search(String query) async {
    final db = await _db;
    final q = '%${query.toLowerCase()}%';
    final rows = await db.query('products',
        where: 'LOWER(name) LIKE ? OR barcode LIKE ?',
        whereArgs: [q, q],
        orderBy: 'name ASC');
    return rows.map(ProductModel.fromMap).toList();
  }

  /// One page of active products for the POS panel. Every filter runs in
  /// SQL, so the cost stays small with 100 000+ products: the screen only
  /// ever holds one page at a time.
  ///
  /// [soldFrom]/[soldTo] keep only products sold in that period.
  Future<List<ProductModel>> page({
    String? categoryId,
    String query = '',
    DateTime? soldFrom,
    DateTime? soldTo,
    int limit = 60,
    int offset = 0,
  }) async {
    final db = await _db;
    final where = <String>['p.is_active = 1'];
    final args = <Object?>[];
    if (categoryId != null) {
      where.add('p.category_id = ?');
      args.add(categoryId);
    }
    final q = query.trim().toLowerCase();
    if (q.isNotEmpty) {
      final esc = q
          .replaceAll('\\', '\\\\')
          .replaceAll('%', r'\%')
          .replaceAll('_', r'\_');
      final like = '%$esc%';
      where.add(
          "(LOWER(p.name) LIKE ? ESCAPE '\\' OR p.barcode LIKE ? ESCAPE '\\' "
          "OR LOWER(p.article) LIKE ? ESCAPE '\\' OR LOWER(p.sku) LIKE ? ESCAPE '\\')");
      args.addAll([like, like, like, like]);
    }
    if (soldFrom != null && soldTo != null) {
      where.add('''p.id IN (
          SELECT si.product_id FROM sale_items si
          JOIN sales s ON s.id = si.sale_id
          WHERE s.created_at >= ? AND s.created_at <= ? AND si.quantity > 0)''');
      args.addAll([soldFrom.toIso8601String(), soldTo.toIso8601String()]);
    }
    args.addAll([limit, offset]);
    final rows = await db.rawQuery(
        'SELECT p.* FROM products p WHERE ${where.join(' AND ')} '
        'ORDER BY p.name COLLATE NOCASE ASC, p.id ASC LIMIT ? OFFSET ?',
        args);
    return rows.map(ProductModel.fromMap).toList();
  }

  /// Fresh copies of these products (to refresh stock numbers on screen).
  Future<List<ProductModel>> getByIds(List<String> ids) async {
    if (ids.isEmpty) return const [];
    final db = await _db;
    final out = <ProductModel>[];
    for (var i = 0; i < ids.length; i += 400) {
      final chunk = ids.sublist(i, i + 400 > ids.length ? ids.length : i + 400);
      final marks = List.filled(chunk.length, '?').join(',');
      final rows =
          await db.rawQuery('SELECT * FROM products WHERE id IN ($marks)', chunk);
      out.addAll(rows.map(ProductModel.fromMap));
    }
    return out;
  }

  /// Exact barcode (or SKU) lookup for the scanner — one indexed query.
  Future<ProductModel?> findForScan(String code) async {
    final c = code.trim();
    if (c.isEmpty) return null;
    final db = await _db;
    var rows = await db.query('products',
        where: 'barcode = ? AND is_active = 1', whereArgs: [c], limit: 1);
    if (rows.isEmpty) {
      rows = await db.query('products',
          where: "sku = ? AND sku <> '' AND is_active = 1",
          whereArgs: [c],
          limit: 1);
    }
    if (rows.isEmpty) {
      // an old barcode kept after the product got the new format
      return BarcodeDao.instance.findByAlias(db, c);
    }
    return ProductModel.fromMap(rows.first);
  }

  Future<List<ProductModel>> getLowStock() async {
    final db = await _db;
    final rows = await db.rawQuery(
        'SELECT * FROM products WHERE stock <= low_stock_alert AND is_active = 1');
    return rows.map(ProductModel.fromMap).toList();
  }

  Future<void> insert(ProductModel p) async {
    final db = await _db;
    final code = await BarcodeDao.instance.ensureArticleCode(db, p);
    await db.insert('products', p.copyWith(articleCode: code).toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> update(ProductModel p) async {
    final db = await _db;
    final code = await BarcodeDao.instance.ensureArticleCode(db, p);
    await db.update('products', p.copyWith(articleCode: code).toMap(),
        where: 'id = ?', whereArgs: [p.id]);
  }

  Future<void> updateStock(String id, double newStock) async {
    final db = await _db;
    await db.update(
      'products',
      {'stock': newStock, 'updated_at': DateTime.now().toIso8601String()},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> decrementStock(String id, double qty) async {
    final db = await _db;
    await db.rawUpdate(
        'UPDATE products SET stock = MAX(0, stock - ?), updated_at = ? WHERE id = ?',
        [qty, DateTime.now().toIso8601String(), id]);
  }

  Future<void> delete(String id) async {
    final db = await _db;
    await db.delete('products', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> count({bool activeOnly = false}) async {
    final db = await _db;
    final where = activeOnly ? 'WHERE is_active = 1' : '';
    final res = await db.rawQuery('SELECT COUNT(*) as c FROM products $where');
    return Sqflite.firstIntValue(res) ?? 0;
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  CustomerDao
// ═══════════════════════════════════════════════════════════════════════════════

class CustomerDao {
  CustomerDao._();
  static final CustomerDao instance = CustomerDao._();

  Future<List<CustomerModel>> getAll({bool activeOnly = false}) async {
    final db = await _db;
    final where = activeOnly ? 'is_active = 1' : null;
    final rows = await db.query('customers', where: where, orderBy: 'name ASC');
    return rows.map(CustomerModel.fromMap).toList();
  }

  Future<List<CustomerModel>> getWithKata() async {
    final db = await _db;
    final rows = await db.query('customers',
        where: 'kata_balance > 0', orderBy: 'kata_balance DESC');
    return rows.map(CustomerModel.fromMap).toList();
  }

  Future<CustomerModel?> getById(String id) async {
    final db = await _db;
    final rows =
        await db.query('customers', where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : CustomerModel.fromMap(rows.first);
  }

  Future<List<CustomerModel>> search(String query) async {
    final db = await _db;
    final q = '%${query.toLowerCase()}%';
    final rows = await db.query('customers',
        where: 'LOWER(name) LIKE ? OR phone LIKE ?',
        whereArgs: [q, q],
        orderBy: 'name ASC');
    return rows.map(CustomerModel.fromMap).toList();
  }

  Future<void> insert(CustomerModel c) async {
    final db = await _db;
    await db.insert('customers', c.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> update(CustomerModel c) async {
    final db = await _db;
    await db.update('customers', c.toMap(), where: 'id = ?', whereArgs: [c.id]);
  }

  Future<void> updateKataBalance(String id, double newBalance) async {
    final db = await _db;
    await db.update(
      'customers',
      {
        'kata_balance': newBalance,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> incrementVisit(String id, double amountSpent) async {
    final db = await _db;
    await db.rawUpdate('''
      UPDATE customers
      SET total_visits = total_visits + 1,
          total_spent  = total_spent  + ?,
          last_visit   = ?,
          updated_at   = ?
      WHERE id = ?
    ''', [
      amountSpent,
      DateTime.now().toIso8601String(),
      DateTime.now().toIso8601String(),
      id
    ]);
  }

  Future<void> delete(String id) async {
    final db = await _db;
    await db.delete('customers', where: 'id = ?', whereArgs: [id]);
  }

  Future<double> totalKataOutstanding() async {
    final db = await _db;
    final res =
        await db.rawQuery('SELECT SUM(kata_balance) as total FROM customers');
    return (res.first['total'] as num? ?? 0).toDouble();
  }

  Future<int> count({bool activeOnly = false}) async {
    final db = await _db;
    final where = activeOnly ? 'WHERE is_active = 1' : '';
    final res = await db.rawQuery('SELECT COUNT(*) as c FROM customers $where');
    return Sqflite.firstIntValue(res) ?? 0;
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  SaleDao
// ═══════════════════════════════════════════════════════════════════════════════

class SaleDao {
  SaleDao._();
  static final SaleDao instance = SaleDao._();

  /// Insert sale + items + decrement stock + update customer in one transaction
  ///
  /// Returns the invoice number that was really saved. Normally that is
  /// [sale.invoiceNo]; if another PC took the same number a moment earlier
  /// (several PCs on one main PC) a fresh number is used, so one sale can
  /// never overwrite another.
  Future<String> completeSale({
    required SaleModel sale,
    required List<SaleItemModel> items,
    String? customerId,
  }) async {
    final db = await _db;
    var savedInvoice = sale.invoiceNo;
    await db.transaction((txn) async {
      // 0. Is this invoice number already used by a DIFFERENT sale?
      final clash = await txn.query('sales',
          columns: ['id'],
          where: 'invoice_no = ? AND id <> ?',
          whereArgs: [sale.invoiceNo, sale.id],
          limit: 1);
      if (clash.isNotEmpty) {
        savedInvoice = await _freshInvoiceNo(txn, sale.invoiceNo);
      }

      // 1. Insert sale header
      final saleMap = sale.toMap();
      saleMap['invoice_no'] = savedInvoice;
      await txn.insert('sales', saleMap,
          conflictAlgorithm: ConflictAlgorithm.replace);

      // 2. Insert line items + update stock
      // Positive qty = sale → decrement stock
      // Negative qty = return → DO NOT touch stock here (processReturn handles it)
      for (final item in items) {
        final itemMap = item.toMap();
        if (item.costPrice == 0) {
          // Not supplied → snapshot the product's current cost price.
          final pr = await txn.query('products',
              columns: ['cost_price'],
              where: 'id = ?',
              whereArgs: [item.productId],
              limit: 1);
          if (pr.isNotEmpty) {
            itemMap['cost_price'] =
                (pr.first['cost_price'] as num?)?.toDouble() ?? 0;
          }
        }
        await txn.insert('sale_items', itemMap,
            conflictAlgorithm: ConflictAlgorithm.replace);
        if (item.quantity > 0) {
          await txn.rawUpdate(
              'UPDATE products SET stock = MAX(0, stock - ?), updated_at = ? WHERE id = ?',
              [
                item.quantity,
                DateTime.now().toIso8601String(),
                item.productId
              ]);
        }
        // quantity < 0 = return — stock restored by processReturn separately
      }

      // 3. Update customer stats if applicable
      if (customerId != null) {
        final isKata = sale.paymentMethod == 'Kata';
        if (isKata) {
          // Add to kata balance
          await txn.rawUpdate('''
            UPDATE customers
            SET kata_balance  = kata_balance  + ?,
                total_visits  = total_visits  + 1,
                total_spent   = total_spent   + ?,
                last_visit    = ?,
                updated_at    = ?
            WHERE id = ?
          ''', [
            sale.total,
            sale.total,
            DateTime.now().toIso8601String(),
            DateTime.now().toIso8601String(),
            customerId
          ]);
          // Insert kata record
          await txn.insert(
              'kata_payments',
              KataPaymentModel(
                id: '${sale.id}_kata',
                customerId: customerId,
                saleId: sale.id,
                amount: sale.total,
                paymentMethod: 'Kata',
                type: TransactionType.kata,
                createdAt: sale.createdAt,
              ).toMap());
        } else {
          await txn.rawUpdate('''
            UPDATE customers
            SET total_visits = total_visits + 1,
                total_spent  = total_spent  + ?,
                last_visit   = ?,
                updated_at   = ?
            WHERE id = ?
          ''', [
            sale.total,
            DateTime.now().toIso8601String(),
            DateTime.now().toIso8601String(),
            customerId
          ]);
        }
      }
    });
    return savedInvoice;
  }

  /// A free invoice number. INV-… sales continue after the highest number in
  /// use; anything else (RET-…) gets a numeric suffix until it is free.
  Future<String> _freshInvoiceNo(DatabaseExecutor txn, String wanted) async {
    if (wanted.startsWith('INV-')) {
      final r = await txn.rawQuery(
          "SELECT MAX(CAST(SUBSTR(invoice_no, 5) AS INTEGER)) AS m "
          "FROM sales WHERE invoice_no LIKE 'INV-%'");
      final m = ((r.first['m'] as num?) ?? 1000).toInt();
      return 'INV-${m + 1}';
    }
    for (var n = 2; n < 1000; n++) {
      final cand = '$wanted-$n';
      final used = await txn.query('sales',
          columns: ['id'], where: 'invoice_no = ?', whereArgs: [cand], limit: 1);
      if (used.isEmpty) return cand;
    }
    return '$wanted-${DateTime.now().millisecondsSinceEpoch}';
  }

  Future<List<SaleModel>> getAll({int limit = 50, int offset = 0}) async {
    final db = await _db;
    final rows = await db.query('sales',
        orderBy: 'created_at DESC', limit: limit, offset: offset);
    return rows.map(SaleModel.fromMap).toList();
  }

  Future<List<SaleModel>> getByDateRange(DateTime from, DateTime to) async {
    final db = await _db;
    final rows = await db.query('sales',
        where: 'created_at >= ? AND created_at <= ?',
        whereArgs: [from.toIso8601String(), to.toIso8601String()],
        orderBy: 'created_at DESC');
    return rows.map(SaleModel.fromMap).toList();
  }

  Future<List<SaleModel>> getByCustomer(String customerId) async {
    final db = await _db;
    final rows = await db.query('sales',
        where: 'customer_id = ?',
        whereArgs: [customerId],
        orderBy: 'created_at DESC');
    return rows.map(SaleModel.fromMap).toList();
  }

  Future<SaleModel?> getById(String id) async {
    final db = await _db;
    final rows =
        await db.query('sales', where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : SaleModel.fromMap(rows.first);
  }

  /// Sales (not returns) that contain [productId], newest first.
  Future<List<SaleModel>> salesWithProduct(String productId,
      {int limit = 30}) async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT DISTINCT s.* FROM sales s
      JOIN sale_items si ON si.sale_id = s.id
      WHERE si.product_id = ? AND s.total >= 0 AND si.quantity > 0
      ORDER BY s.created_at DESC LIMIT ?
    ''', [productId, limit]);
    return rows.map(SaleModel.fromMap).toList();
  }

  /// One sale by its invoice number (any capitals), or null.
  Future<SaleModel?> getByInvoiceNo(String invoiceNo) async {
    final db = await _db;
    final rows = await db.rawQuery(
        'SELECT * FROM sales WHERE UPPER(invoice_no) = UPPER(?) LIMIT 1',
        [invoiceNo.trim()]);
    return rows.isEmpty ? null : SaleModel.fromMap(rows.first);
  }

  Future<List<SaleItemModel>> getItemsForSale(String saleId) async {
    final db = await _db;
    final rows =
        await db.query('sale_items', where: 'sale_id = ?', whereArgs: [saleId]);
    return rows.map(SaleItemModel.fromMap).toList();
  }

  // ── Analytics queries ─────────────────────────────────────────────────────

  Future<double> totalRevenue({DateTime? from, DateTime? to}) async {
    final db = await _db;
    final where = _dateWhere(from, to);
    final res = await db.rawQuery(
        'SELECT SUM(total) as total FROM sales ${where['clause']}',
        where['args'] as List);
    return (res.first['total'] as num? ?? 0).toDouble();
  }

  /// REAL profit on goods for a period:
  ///   Σ over sales of ( total − tax − cost of the items sold )
  /// Returns are stored as sales with a negative total and negative item
  /// quantities, so they subtract automatically: a returned item removes
  /// its sale price AND adds back its cost → net profit from it = 0.
  /// Expenses are NOT included here (reports subtract them separately).
  Future<double> grossProfit({DateTime? from, DateTime? to}) async {
    final db = await _db;
    final hasRange = from != null && to != null;
    final res = await db.rawQuery('''
      SELECT COALESCE(SUM(s.total - s.tax_amount - COALESCE(c.cost, 0)), 0) AS profit
      FROM sales s
      LEFT JOIN (
        SELECT sale_id, SUM(cost_price * quantity) AS cost
        FROM sale_items GROUP BY sale_id
      ) c ON c.sale_id = s.id
      ${hasRange ? 'WHERE s.created_at >= ? AND s.created_at <= ?' : ''}
    ''', hasRange ? [from.toIso8601String(), to.toIso8601String()] : []);
    return (res.first['profit'] as num? ?? 0).toDouble();
  }

  /// Quantity already returned per productId for one original invoice
  /// (return invoices are named RET-<invoice>, RET-<invoice>-2, …).
  Future<Map<String, double>> returnedQtyByProduct(String invoiceNo) async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT si.product_id AS pid, SUM(-si.quantity) AS qty
      FROM sale_items si JOIN sales s ON s.id = si.sale_id
      WHERE si.quantity < 0
        AND (s.invoice_no = ? OR s.invoice_no LIKE ?)
      GROUP BY si.product_id
    ''', ['RET-$invoiceNo', 'RET-$invoiceNo-%']);
    return {
      for (final r in rows)
        r['pid'] as String: (r['qty'] as num? ?? 0).toDouble()
    };
  }

  /// Next free return invoice number for an original invoice.
  Future<String> nextReturnInvoiceNo(String invoiceNo) async {
    final db = await _db;
    final res = await db.rawQuery(
        'SELECT COUNT(*) AS n FROM sales WHERE invoice_no = ? OR invoice_no LIKE ?',
        ['RET-$invoiceNo', 'RET-$invoiceNo-%']);
    final n = (res.first['n'] as num? ?? 0).toInt();
    return n == 0 ? 'RET-$invoiceNo' : 'RET-$invoiceNo-${n + 1}';
  }

  Future<Map<String, double>> revenueByPaymentMethod(
      {DateTime? from, DateTime? to}) async {
    final db = await _db;
    final where = _dateWhere(from, to);
    final rows = await db.rawQuery('''
      SELECT payment_method, SUM(total) as total
      FROM sales ${where['clause']}
      GROUP BY payment_method
    ''', where['args'] as List);
    return {
      for (final r in rows)
        r['payment_method'] as String: (r['total'] as num).toDouble()
    };
  }

  Future<List<Map<String, dynamic>>> topProducts(
      {DateTime? from, DateTime? to, int limit = 10}) async {
    final db = await _db;
    String joinWhere = '';
    final args = <dynamic>[];
    if (from != null && to != null) {
      joinWhere = 'WHERE s.created_at >= ? AND s.created_at <= ?';
      args.addAll([from.toIso8601String(), to.toIso8601String()]);
    }
    return db.rawQuery('''
      SELECT si.product_name, si.product_id,
             SUM(si.quantity) as total_qty,
             SUM(si.subtotal) as total_revenue
      FROM sale_items si
      JOIN sales s ON si.sale_id = s.id
      $joinWhere
      GROUP BY si.product_id
      ORDER BY total_revenue DESC
      LIMIT ?
    ''', [...args, limit]);
  }

  Future<String> nextInvoiceNumber() async {
    final db = await _db;
    // Highest INV- number, not the last row: the last row can be a return
    // (RET-INV-1001-2) and would restart the numbering.
    final res = await db.rawQuery(
        "SELECT MAX(CAST(SUBSTR(invoice_no, 5) AS INTEGER)) AS m "
        "FROM sales WHERE invoice_no LIKE 'INV-%'");
    final last = (res.first['m'] as num?)?.toInt() ?? 1000;
    return 'INV-${last + 1}';
  }

  /// Saves a return made on the POS screen: the negative sale, its items, the
  /// stock going back and the customer's khata. All in one transaction, so a
  /// failure saves nothing at all. Returns the invoice number used.
  ///
  /// [sale] must have a negative total and [items] negative quantities.
  /// [billNo] is the original invoice; null when there is no bill.
  Future<String> completeReturn({
    required SaleModel sale,
    required List<SaleItemModel> items,
    String? billNo,
  }) async {
    if (items.isEmpty || sale.total >= 0 || items.any((i) => i.quantity >= 0)) {
      throw ArgumentError('Not a valid return');
    }
    final db = await _db;
    return db.transaction((txn) async {
      final now = DateTime.now().toIso8601String();

      final back = <String, double>{};
      for (final i in items) {
        back[i.productId] = (back[i.productId] ?? 0) - i.quantity;
      }

      // Another PC may have returned the same bill a moment ago.
      if (billNo != null) {
        final sold = await _qtyMap(
            txn,
            'SELECT si.product_id AS pid, SUM(si.quantity) AS qty '
            'FROM sale_items si JOIN sales s ON s.id = si.sale_id '
            'WHERE s.invoice_no = ? GROUP BY si.product_id',
            [billNo]);
        final done = await _qtyMap(
            txn,
            'SELECT si.product_id AS pid, SUM(-si.quantity) AS qty '
            'FROM sale_items si JOIN sales s ON s.id = si.sale_id '
            'WHERE si.quantity < 0 AND (s.invoice_no = ? OR s.invoice_no LIKE ?) '
            'GROUP BY si.product_id',
            ['RET-$billNo', 'RET-$billNo-%']);
        for (final e in back.entries) {
          final left = (sold[e.key] ?? 0) - (done[e.key] ?? 0);
          if (e.value > left + 0.0001) {
            throw StateError('Already returned on bill $billNo');
          }
        }
      }

      final String invoiceNo;
      if (billNo != null) {
        final first = 'RET-$billNo';
        final used = await txn.query('sales',
            columns: ['id'],
            where: 'invoice_no = ?',
            whereArgs: [first],
            limit: 1);
        invoiceNo = used.isEmpty ? first : await _freshInvoiceNo(txn, first);
      } else {
        final r = await txn.rawQuery(
            "SELECT MAX(CAST(SUBSTR(invoice_no, 9) AS INTEGER)) AS m "
            "FROM sales WHERE invoice_no LIKE 'RET-POS-%'");
        invoiceNo = 'RET-POS-${((r.first['m'] as num?)?.toInt() ?? 0) + 1}';
      }

      await txn.insert('sales', {...sale.toMap(), 'invoice_no': invoiceNo});
      for (final i in items) {
        await txn.insert('sale_items', i.toMap());
      }

      for (final e in back.entries) {
        final n = await txn.rawUpdate(
            'UPDATE products SET stock = stock + ?, updated_at = ? WHERE id = ?',
            [e.value, now, e.key]);
        if (n == 0) throw StateError('Product no longer exists');
      }

      final customerId = sale.customerId;
      final amount = -sale.total;
      final isKata = sale.paymentMethod == 'Kata';
      if (customerId != null) {
        final n = await txn.rawUpdate(
            'UPDATE customers SET total_spent = total_spent - ?, '
            'kata_balance = kata_balance - ?, updated_at = ? WHERE id = ?',
            [amount, isKata ? amount : 0, now, customerId]);
        if (isKata && n == 0) throw StateError('Customer no longer exists');
      }
      if (isKata) {
        if (customerId == null) throw StateError('Kata return needs a customer');
        await txn.insert('kata_payments', {
          'id': 'kr-${sale.id}',
          'customer_id': customerId,
          'sale_id': sale.id,
          'amount': amount,
          'payment_method': 'Return',
          'note': 'Return $invoiceNo',
          'type': 'payment',
          'created_at': sale.createdAt.toIso8601String(),
        });
      }
      return invoiceNo;
    });
  }

  Future<Map<String, double>> _qtyMap(
      DatabaseExecutor txn, String sql, List<Object?> args) async {
    final rows = await txn.rawQuery(sql, args);
    return {
      for (final r in rows)
        r['pid'] as String: (r['qty'] as num?)?.toDouble() ?? 0
    };
  }

  Map<String, dynamic> _dateWhere(DateTime? from, DateTime? to) {
    if (from == null || to == null) {
      return {'clause': '', 'args': <dynamic>[]};
    }
    return {
      'clause': 'WHERE created_at >= ? AND created_at <= ?',
      'args': [from.toIso8601String(), to.toIso8601String()],
    };
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  KataDao
// ═══════════════════════════════════════════════════════════════════════════════

class KataDao {
  KataDao._();
  static final KataDao instance = KataDao._();

  Future<List<KataPaymentModel>> getByCustomer(String customerId) async {
    final db = await _db;
    final rows = await db.query('kata_payments',
        where: 'customer_id = ?',
        whereArgs: [customerId],
        orderBy: 'created_at DESC');
    return rows.map(KataPaymentModel.fromMap).toList();
  }

  Future<List<KataPaymentModel>> getByDateRange(
      DateTime from, DateTime to) async {
    final db = await _db;
    final rows = await db.query('kata_payments',
        where: 'created_at >= ? AND created_at <= ?',
        whereArgs: [from.toIso8601String(), to.toIso8601String()],
        orderBy: 'created_at DESC');
    return rows.map(KataPaymentModel.fromMap).toList();
  }

  Future<List<KataPaymentModel>> getAll() async {
    final db = await _db;
    final rows = await db.query('kata_payments', orderBy: 'created_at DESC');
    return rows.map(KataPaymentModel.fromMap).toList();
  }

  /// Record a standalone payment (customer paying off kata)
  Future<void> recordPayment({
    required String id,
    required String customerId,
    required double amount,
    required String method,
    String note = '',
  }) async {
    final db = await _db;
    await db.transaction((txn) async {
      await txn.insert(
          'kata_payments',
          KataPaymentModel(
            id: id,
            customerId: customerId,
            amount: amount,
            paymentMethod: method,
            note: note,
            type: TransactionType.payment,
            createdAt: DateTime.now(),
          ).toMap());

      await txn.rawUpdate('''
        UPDATE customers
        SET kata_balance = MAX(0, kata_balance - ?),
            updated_at   = ?
        WHERE id = ?
      ''', [amount, DateTime.now().toIso8601String(), customerId]);
    });
  }

  Future<void> insert(KataPaymentModel k) async {
    final db = await _db;
    await db.insert('kata_payments', k.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  ExpenseDao
// ═══════════════════════════════════════════════════════════════════════════════

class ExpenseDao {
  ExpenseDao._();
  static final ExpenseDao instance = ExpenseDao._();

  Future<List<ExpenseModel>> getAll({int limit = 100, int offset = 0}) async {
    final db = await _db;
    final rows = await db.query('expenses',
        orderBy: 'date DESC', limit: limit, offset: offset);
    return rows.map(ExpenseModel.fromMap).toList();
  }

  Future<List<ExpenseModel>> getByDateRange(DateTime from, DateTime to) async {
    final db = await _db;
    final rows = await db.query('expenses',
        where: 'date >= ? AND date <= ?',
        whereArgs: [from.toIso8601String(), to.toIso8601String()],
        orderBy: 'date DESC');
    return rows.map(ExpenseModel.fromMap).toList();
  }

  Future<List<ExpenseModel>> getByCategory(String category) async {
    final db = await _db;
    final rows = await db.query('expenses',
        where: 'category = ?', whereArgs: [category], orderBy: 'date DESC');
    return rows.map(ExpenseModel.fromMap).toList();
  }

  Future<void> insert(ExpenseModel e) async {
    final db = await _db;
    await db.insert('expenses', e.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> update(ExpenseModel e) async {
    final db = await _db;
    await db.update('expenses', e.toMap(), where: 'id = ?', whereArgs: [e.id]);
  }

  Future<void> delete(String id) async {
    final db = await _db;
    await db.delete('expenses', where: 'id = ?', whereArgs: [id]);
  }

  Future<double> totalByDateRange(DateTime from, DateTime to) async {
    final db = await _db;
    final res = await db.rawQuery('''
      SELECT SUM(amount) as total FROM expenses
      WHERE date >= ? AND date <= ?
    ''', [from.toIso8601String(), to.toIso8601String()]);
    return (res.first['total'] as num? ?? 0).toDouble();
  }

  Future<Map<String, double>> totalByCategory(
      DateTime from, DateTime to) async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT category, SUM(amount) as total FROM expenses
      WHERE date >= ? AND date <= ?
      GROUP BY category
    ''', [from.toIso8601String(), to.toIso8601String()]);
    return {
      for (final r in rows)
        r['category'] as String: (r['total'] as num).toDouble()
    };
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  SettingsDao
// ═══════════════════════════════════════════════════════════════════════════════

class SettingsDao {
  SettingsDao._();
  static final SettingsDao instance = SettingsDao._();

  Future<AppSettings> get() async {
    final db = await _db;
    final rows =
        await db.query('settings', where: 'id = ?', whereArgs: [1], limit: 1);
    if (rows.isEmpty) return const AppSettings();
    return AppSettings.fromMap(rows.first);
  }

  Future<void> save(AppSettings s) async {
    final db = await _db;
    await db.insert('settings', s.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> update(AppSettings s) async {
    final db = await _db;
    final map = s.toMap()..remove('id');
    final n = await db.update('settings', map, where: 'id = ?', whereArgs: [1]);
    if (n == 0) {
      // Row was missing — an UPDATE would have silently saved nothing.
      await db.insert('settings', s.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }
}
