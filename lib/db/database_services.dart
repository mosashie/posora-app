// lib/src/data/database/database_service.dart
// High-level service used by controllers.
// Controllers call this — never call DAOs directly from controllers.

import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:file_picker/file_picker.dart';
import 'package:posora/src/models/app_models.dart';
import 'package:posora/src/store/store_profile.dart';
import 'package:posora/utils/utils.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'database_helper.dart';
import 'daos.dart';

class DatabaseService {
  DatabaseService._();
  static final DatabaseService instance = DatabaseService._();

  // Quick references
  final _catDao = CategoryDao.instance;
  final _prodDao = ProductDao.instance;
  final _custDao = CustomerDao.instance;
  final _saleDao = SaleDao.instance;
  final _kataDao = KataDao.instance;
  final _expenseDao = ExpenseDao.instance;
  final _settingsDao = SettingsDao.instance;

  // ── Initialization ────────────────────────────────────────────────────────

  /// Called once on app start — opens DB, seeds if empty
  Future<void> init() async {
    await DatabaseHelper.instance.database; // triggers _onCreate if new
    await _seedIfEmpty();
  }

  /// A brand-new database gets NO demo products / customers / expenses any
  /// more. The categories come from the store type picked in the setup
  /// wizard (see [applyStoreTypeDefaults]). Only the built-in "Walk-in
  /// Customer" is created, because the POS needs it.
  Future<void> _seedIfEmpty() async {
    final db = await DatabaseHelper.instance.database;
    final rows = await db
        .query('customers', where: 'id = ?', whereArgs: ['walk-in'], limit: 1);
    if (rows.isNotEmpty) return;
    final catCount = await _catDao.count();
    if (catCount > 0) return; // existing shop — leave its data alone
    final now = DateTime.now();
    await _custDao.insert(CustomerModel(
        id: 'walk-in',
        name: 'Walk-in Customer',
        phone: '—',
        address: 'Walk-in',
        isActive: true,
        joinedDate: now,
        createdAt: now,
        updatedAt: now));
  }

  // Names created by the OLD built-in demo data. If a database holds nothing
  // but these (and has no sales), it is safe to swap them for the categories
  // of the chosen store type.
  static const _demoCategoryNames = {
    'Groceries', 'Beverages', 'Snacks', 'Personal'
  };
  static const _demoProductNames = {
    'Basmati Rice 1kg', 'Sunflower Oil 1L', 'Atta Flour 5kg', 'Sugar 1kg',
    'Salt 800g', 'Pepsi 1.5L', 'Mineral Water 1L', 'Nestle Milk 1L',
    'Lays Masala', 'Pringles Original', 'Kurkure', 'Biscuit Pack',
    'Shampoo 200ml', 'Soap Bar', 'Toothpaste',
  };

  /// Called when the setup wizard finishes. Gives a new shop the categories
  /// of its store type (shoes → Men Shoes, Slippers …; fabric → Lawn,
  /// Cotton …).
  ///   • empty database, or only the old demo data → replaced
  ///   • a shop that already has its own data → nothing is deleted;
  ///     for a non-general type the missing starter categories are added
  Future<void> applyStoreTypeDefaults(StoreProfile profile) async {
    final db = await DatabaseHelper.instance.database;
    await db.transaction((txn) async {
      final cats = await txn.query('categories');
      final prods = await txn.query('products');
      final saleRows = await txn.rawQuery('SELECT COUNT(*) AS c FROM sales');
      final sales = ((saleRows.first['c'] as num?) ?? 0).toInt();

      final onlyDemo = sales == 0 &&
          prods.every((r) => _demoProductNames.contains(r['name'])) &&
          cats.every((r) => _demoCategoryNames.contains(r['name']));

      if (onlyDemo) {
        await txn.delete('products');
        await txn.delete('categories');
      } else if (profile.type == StoreType.general) {
        return; // existing grocery shop: keep exactly what it has
      }

      final have = (onlyDemo ? <Map<String, Object?>>[] : cats)
          .map((r) => (r['name'] as String).toLowerCase())
          .toSet();
      final now = DateTime.now().toIso8601String();
      for (final c in profile.defaultCategories) {
        if (have.contains(c.name.toLowerCase())) continue;
        await txn.insert('categories', {
          'id': newId(),
          'name': c.name,
          'emoji': c.emoji,
          'color': c.color,
          'created_at': now,
        });
      }
    });
    DatabaseHelper.instance.notifyChange('categories');
    DatabaseHelper.instance.notifyChange('products');
  }

  // ── Category operations ───────────────────────────────────────────────────

  Future<List<CategoryModel>> getCategories() => _catDao.getAll();
  Future<void> saveCategory(CategoryModel c) => _catDao.insert(c);
  Future<void> updateCategory(CategoryModel c) => _catDao.update(c);
  Future<void> deleteCategory(String id) => _catDao.delete(id);

  // ── Product operations ────────────────────────────────────────────────────

  Future<List<ProductModel>> getProducts({bool activeOnly = false}) =>
      _prodDao.getAll(activeOnly: activeOnly);
  Future<List<ProductModel>> searchProducts(String q) => _prodDao.search(q);

  /// One page of products for the POS panel (all filtering done in SQL).
  Future<List<ProductModel>> getProductsPage({
    String? categoryId,
    String query = '',
    DateTime? soldFrom,
    DateTime? soldTo,
    int limit = 60,
    int offset = 0,
  }) =>
      _prodDao.page(
          categoryId: categoryId,
          query: query,
          soldFrom: soldFrom,
          soldTo: soldTo,
          limit: limit,
          offset: offset);
  Future<List<ProductModel>> getProductsByIds(List<String> ids) =>
      _prodDao.getByIds(ids);
  Future<ProductModel?> findProductForScan(String code) =>
      _prodDao.findForScan(code);
  Future<List<ProductModel>> getLowStockProducts() => _prodDao.getLowStock();
  Future<void> saveProduct(ProductModel p) => _prodDao.insert(p);
  Future<void> updateProduct(ProductModel p) => _prodDao.update(p);
  Future<void> deleteProduct(String id) => _prodDao.delete(id);
  Future<void> updateProductStock(String id, double qty) =>
      _prodDao.updateStock(id, qty);

  // ── Customer operations ───────────────────────────────────────────────────

  Future<List<CustomerModel>> getCustomers({bool activeOnly = false}) =>
      _custDao.getAll(activeOnly: activeOnly);
  Future<List<CustomerModel>> getCustomersWithKata() => _custDao.getWithKata();
  Future<List<CustomerModel>> searchCustomers(String q) => _custDao.search(q);
  // Every customer change is announced, so the Customers screen and the POS
  // customer list (on this PC and on the other PCs) update at once.
  Future<void> saveCustomer(CustomerModel c) async {
    await _custDao.insert(c);
    DatabaseHelper.instance.notifyChange('customers');
  }

  Future<void> updateCustomer(CustomerModel c) async {
    await _custDao.update(c);
    DatabaseHelper.instance.notifyChange('customers');
  }

  Future<void> deleteCustomer(String id) async {
    await _custDao.delete(id);
    DatabaseHelper.instance.notifyChange('customers');
  }

  // ── Sale operations ───────────────────────────────────────────────────────

  /// Returns the invoice number that was really saved (see SaleDao).
  Future<String> completeSale({
    required SaleModel sale,
    required List<SaleItemModel> items,
    String? customerId,
  }) async {
    final saved = await _saleDao.completeSale(
        sale: sale, items: items, customerId: customerId);
    DatabaseHelper.instance.notifyChange('sales');
    DatabaseHelper.instance.notifyChange('customers'); // ← ADD
    return saved;
  }

  /// Return made on the POS screen. All or nothing (see SaleDao).
  Future<String> completeReturn({
    required SaleModel sale,
    required List<SaleItemModel> items,
    String? billNo,
  }) async {
    final saved =
        await _saleDao.completeReturn(sale: sale, items: items, billNo: billNo);
    for (final t in ['products', 'sales', 'customers', 'kata_payments']) {
      DatabaseHelper.instance.notifyChange(t);
    }
    return saved;
  }

  Future<String> nextInvoiceNumber() => _saleDao.nextInvoiceNumber();
  Future<List<SaleModel>> getSales({int limit = 50}) =>
      _saleDao.getAll(limit: limit);
  Future<List<SaleModel>> getSalesByDateRange(DateTime from, DateTime to) =>
      _saleDao.getByDateRange(from, to);
  Future<List<SaleItemModel>> getSaleItems(String saleId) =>
      _saleDao.getItemsForSale(saleId);
  Future<List<SaleModel>> getSalesWithProduct(String productId,
          {int limit = 30}) =>
      _saleDao.salesWithProduct(productId, limit: limit);
  Future<SaleModel?> getSaleByInvoiceNo(String invoiceNo) =>
      _saleDao.getByInvoiceNo(invoiceNo);

  // ── Kata operations ───────────────────────────────────────────────────────

  Future<List<KataPaymentModel>> getKataByCustomer(String id) =>
      _kataDao.getByCustomer(id);

  /// Sale on kata (customer buys on credit) → kata_balance INCREASES
  Future<void> recordKataPayment({
    required String customerId,
    required double amount,
    required String method,
    String note = '',
  }) async {
    // NOTE: we do NOT call _kataDao.recordPayment here.
    // That DAO writes its own row AND adjusts the balance the other way,
    // which produced two transactions that cancelled each other out.
    final db = await DatabaseHelper.instance.database;
    final nowIso = DateTime.now().toIso8601String();

    // 1. one transaction row
    await db.insert('kata_payments', {
      'id': newId(),
      'customer_id': customerId,
      'sale_id': null,
      'amount': amount,
      'payment_method': method,
      'note': note,
      'type': 'kata',
      'created_at': nowIso,
    });

    // 2. one balance increase
    await db.rawUpdate('''
      UPDATE customers
      SET kata_balance = kata_balance + ?,
          total_spent  = total_spent + ?,
          total_visits = total_visits + 1,
          last_visit   = ?,
          updated_at   = ?
      WHERE id = ?
    ''', [amount, amount, nowIso, nowIso, customerId]);

    DatabaseHelper.instance.notifyChange('kata_payments');
    DatabaseHelper.instance.notifyChange('customers');
  }

  /// Customer pays back kata → kata_balance DECREASES.
  /// If they pay more than they owe, balance goes NEGATIVE = store credit.
  Future<void> recordKataPaymentReturn({
    required String customerId,
    required double amount,
    required String method,
    String note = '',
  }) async {
    final db = await DatabaseHelper.instance.database;
    final nowIso = DateTime.now().toIso8601String();

    await db.insert('kata_payments', {
      'id': newId(),
      'customer_id': customerId,
      'sale_id': null,
      'amount': amount,
      'payment_method': method,
      'note': note,
      'type': 'payment',
      'created_at': nowIso,
    });

    await db.rawUpdate('''
      UPDATE customers
      SET kata_balance = kata_balance - ?,
          last_visit   = ?,
          updated_at   = ?
      WHERE id = ?
    ''', [amount, nowIso, nowIso, customerId]);

    DatabaseHelper.instance.notifyChange('kata_payments');
    DatabaseHelper.instance.notifyChange('customers');
  }
  // ── Expense operations ────────────────────────────────────────────────────

  Future<List<ExpenseModel>> getExpenses() => _expenseDao.getAll();
  Future<List<ExpenseModel>> getExpensesByDateRange(
          DateTime from, DateTime to) =>
      _expenseDao.getByDateRange(from, to);
  Future<void> saveExpense(ExpenseModel e) async {
    await _expenseDao.insert(e);
    DatabaseHelper.instance.notifyChange('expenses');
  }

  Future<void> updateExpense(ExpenseModel e) async {
    await _expenseDao.update(e);
    DatabaseHelper.instance.notifyChange('expenses');
  }

  Future<void> deleteExpense(String id) async {
    await _expenseDao.delete(id);
    DatabaseHelper.instance.notifyChange('expenses');
  }

  // ── Settings ──────────────────────────────────────────────────────────────

  Future<AppSettings> getSettings() => _settingsDao.get();
  Future<void> saveSettings(AppSettings s) => _settingsDao.update(s);

  // ── Analytics ────────────────────────────────────────────────────────────

  Future<double> getTotalRevenue({DateTime? from, DateTime? to}) =>
      _saleDao.totalRevenue(from: from, to: to);

  /// Real profit on goods (sale price − cost, returns netted out).
  Future<double> getGrossProfit({DateTime? from, DateTime? to}) =>
      _saleDao.grossProfit(from: from, to: to);

  Future<Map<String, double>> getReturnedQty(String invoiceNo) =>
      _saleDao.returnedQtyByProduct(invoiceNo);

  Future<String> nextReturnInvoiceNo(String invoiceNo) =>
      _saleDao.nextReturnInvoiceNo(invoiceNo);

  Future<Map<String, double>> getRevenueByPaymentMethod(
          {DateTime? from, DateTime? to}) =>
      _saleDao.revenueByPaymentMethod(from: from, to: to);

  Future<List<Map<String, dynamic>>> getTopProducts(
          {DateTime? from, DateTime? to, int limit = 10}) =>
      _saleDao.topProducts(from: from, to: to, limit: limit);

  Future<double> getExpensesTotal(DateTime from, DateTime to) =>
      _expenseDao.totalByDateRange(from, to);

  Future<Map<String, double>> getExpensesByCategory(
          DateTime from, DateTime to) =>
      _expenseDao.totalByCategory(from, to);

  Future<double> getTotalKataOutstanding() => _custDao.totalKataOutstanding();

  // ── Real-time change stream ───────────────────────────────────────────────
  Stream<String> get onDataChange => DatabaseHelper.instance.onChange;

  // ── Export / Import ───────────────────────────────────────────────────────

  /// Export full database as JSON backup file
  Future<String?> exportDatabase() async {
    final cats = await _catDao.getAll();
    final products = await _prodDao.getAll();
    final customers = await _custDao.getAll();
    final sales = await _saleDao.getAll(limit: 99999);
    final katas = await _kataDao.getAll();
    final expenses = await _expenseDao.getAll(limit: 99999);
    final settings = await _settingsDao.get();

    // Build items per sale
    final saleItems = <String, List<Map<String, dynamic>>>{};
    for (final s in sales) {
      final items = await _saleDao.getItemsForSale(s.id);
      saleItems[s.id] = items.map((i) => i.toMap()).toList();
    }

    final data = {
      'version': '1.0.0',
      'app': 'DukanPOS / Posora',
      'exportedAt': DateTime.now().toIso8601String(),
      'settings': settings.toMap(),
      'categories': cats.map((c) => c.toMap()).toList(),
      'products': products.map((p) => p.toMap()).toList(),
      'customers': customers.map((c) => c.toMap()).toList(),
      'sales': sales.map((s) => s.toMap()).toList(),
      'sale_items': saleItems,
      'kata_payments': katas.map((k) => k.toMap()).toList(),
      'expenses': expenses.map((e) => e.toMap()).toList(),
    };

    final json = const JsonEncoder.withIndent('  ').convert(data);
    final dir = await getApplicationDocumentsDirectory();
    final filename = 'dukanpos_backup_${fmtTimestamp()}.json';
    final file = File(p.join(dir.path, filename));
    await file.writeAsString(json);

    debugPrint('[DB] Exported to ${file.path}');
    return file.path;
  }

  /// Import from a JSON backup file picked by the user
  Future<bool> importDatabase() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    if (result == null || result.files.single.path == null) return false;

    final file = File(result.files.single.path!);
    final json = await file.readAsString();
    final data = jsonDecode(json) as Map<String, dynamic>;

    final db = await DatabaseHelper.instance.database;

    await db.transaction((txn) async {
      // Clear existing data (in reverse FK order)
      for (final t in [
        'kata_payments',
        'sale_items',
        'sales',
        'expenses',
        'customers',
        'products',
        'categories'
      ]) {
        await txn.delete(t);
      }

      // Restore
      final cats = (data['categories'] as List).cast<Map<String, dynamic>>();
      for (final c in cats) {
        await txn.insert('categories', c,
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      final prods = (data['products'] as List).cast<Map<String, dynamic>>();
      for (final p in prods) {
        await txn.insert('products', p,
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      final custs = (data['customers'] as List).cast<Map<String, dynamic>>();
      for (final c in custs) {
        await txn.insert('customers', c,
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      final sales = (data['sales'] as List).cast<Map<String, dynamic>>();
      for (final s in sales) {
        await txn.insert('sales', s,
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      final itemsMap = data['sale_items'] as Map<String, dynamic>? ?? {};
      for (final items in itemsMap.values) {
        for (final item in (items as List).cast<Map<String, dynamic>>()) {
          await txn.insert('sale_items', item,
              conflictAlgorithm: ConflictAlgorithm.replace);
        }
      }
      final katas =
          (data['kata_payments'] as List? ?? []).cast<Map<String, dynamic>>();
      for (final k in katas) {
        await txn.insert('kata_payments', k,
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      final exps = (data['expenses'] as List).cast<Map<String, dynamic>>();
      for (final e in exps) {
        await txn.insert('expenses', e,
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      if (data['settings'] != null) {
        await txn.insert('settings', data['settings'] as Map<String, dynamic>,
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });

    debugPrint('[DB] Import complete ✅');
    return true;
  }

  /// Hard reset — wipe everything and re-seed
  Future<void> clearAllData() async {
    final db = await DatabaseHelper.instance.database;
    await db.transaction((txn) async {
      for (final t in [
        'kata_payments',
        'sale_items',
        'sales',
        'expenses',
        'customers',
        'products',
        'categories'
      ]) {
        await txn.delete(t);
      }
    });
    await _seedIfEmpty();
  }

  /// Copy DB file to downloads (desktop) for manual backup
  Future<String?> copyDbToDownloads() async {
    final dbPath = await DatabaseHelper.instance.getDatabasePath();
    final dbFile = File(dbPath);
    if (!await dbFile.exists()) return null;

    Directory? dest;
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      dest = Directory(p.join(
          (await getApplicationDocumentsDirectory()).path, 'DukanPOS Backups'));
    } else {
      dest = await getExternalStorageDirectory();
    }
    if (dest == null) return null;
    await dest.create(recursive: true);

    final filename = 'dukanpos_${fmtTimestamp()}.db';
    final destFile = await dbFile.copy(p.join(dest.path, filename));
    debugPrint('[DB] SQLite file copied to ${destFile.path}');
    return destFile.path;
  }
}
