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

  Future<void> _seedIfEmpty() async {
    final catCount = await _catDao.count();
    if (catCount > 0) return; // already seeded

    debugPrint('[DB] Seeding initial data...');

    // ── Categories
    final cats = [
      CategoryModel(
          id: newId(),
          name: 'Groceries',
          emoji: '🛒',
          color: '#4F6EF7',
          createdAt: DateTime.now()),
      CategoryModel(
          id: newId(),
          name: 'Beverages',
          emoji: '🥤',
          color: '#00C896',
          createdAt: DateTime.now()),
      CategoryModel(
          id: newId(),
          name: 'Snacks',
          emoji: '🍟',
          color: '#FF8C42',
          createdAt: DateTime.now()),
      CategoryModel(
          id: newId(),
          name: 'Personal',
          emoji: '🧴',
          color: '#9B59B6',
          createdAt: DateTime.now()),
    ];
    for (final c in cats) await _catDao.insert(c);

    // ── Products
    final now = DateTime.now();
    final products = [
      ProductModel(
          id: newId(),
          name: 'Basmati Rice 1kg',
          categoryId: cats[0].id,
          price: 280,
          costPrice: 220,
          stock: 45,
          emoji: '🍚',
          createdAt: now,
          updatedAt: now),
      ProductModel(
          id: newId(),
          name: 'Sunflower Oil 1L',
          categoryId: cats[0].id,
          price: 420,
          costPrice: 340,
          stock: 30,
          emoji: '🫙',
          createdAt: now,
          updatedAt: now),
      ProductModel(
          id: newId(),
          name: 'Atta Flour 5kg',
          categoryId: cats[0].id,
          price: 650,
          costPrice: 520,
          stock: 20,
          emoji: '🌾',
          createdAt: now,
          updatedAt: now),
      ProductModel(
          id: newId(),
          name: 'Sugar 1kg',
          categoryId: cats[0].id,
          price: 140,
          costPrice: 110,
          stock: 60,
          emoji: '🍬',
          createdAt: now,
          updatedAt: now),
      ProductModel(
          id: newId(),
          name: 'Salt 800g',
          categoryId: cats[0].id,
          price: 60,
          costPrice: 40,
          stock: 80,
          emoji: '🧂',
          createdAt: now,
          updatedAt: now),
      ProductModel(
          id: newId(),
          name: 'Pepsi 1.5L',
          categoryId: cats[1].id,
          price: 120,
          costPrice: 90,
          stock: 24,
          emoji: '🥤',
          createdAt: now,
          updatedAt: now),
      ProductModel(
          id: newId(),
          name: 'Mineral Water 1L',
          categoryId: cats[1].id,
          price: 50,
          costPrice: 30,
          stock: 48,
          emoji: '💧',
          createdAt: now,
          updatedAt: now),
      ProductModel(
          id: newId(),
          name: 'Nestle Milk 1L',
          categoryId: cats[1].id,
          price: 230,
          costPrice: 185,
          stock: 18,
          emoji: '🥛',
          createdAt: now,
          updatedAt: now),
      ProductModel(
          id: newId(),
          name: 'Lays Masala',
          categoryId: cats[2].id,
          price: 30,
          costPrice: 20,
          stock: 100,
          emoji: '🍟',
          createdAt: now,
          updatedAt: now),
      ProductModel(
          id: newId(),
          name: 'Pringles Original',
          categoryId: cats[2].id,
          price: 250,
          costPrice: 190,
          stock: 15,
          emoji: '🥔',
          createdAt: now,
          updatedAt: now),
      ProductModel(
          id: newId(),
          name: 'Kurkure',
          categoryId: cats[2].id,
          price: 20,
          costPrice: 13,
          stock: 120,
          emoji: '🌽',
          createdAt: now,
          updatedAt: now),
      ProductModel(
          id: newId(),
          name: 'Biscuit Pack',
          categoryId: cats[2].id,
          price: 45,
          costPrice: 32,
          stock: 60,
          emoji: '🍪',
          createdAt: now,
          updatedAt: now),
      ProductModel(
          id: newId(),
          name: 'Shampoo 200ml',
          categoryId: cats[3].id,
          price: 180,
          costPrice: 130,
          stock: 25,
          emoji: '🧴',
          createdAt: now,
          updatedAt: now),
      ProductModel(
          id: newId(),
          name: 'Soap Bar',
          categoryId: cats[3].id,
          price: 65,
          costPrice: 45,
          stock: 40,
          emoji: '🧼',
          createdAt: now,
          updatedAt: now),
      ProductModel(
          id: newId(),
          name: 'Toothpaste',
          categoryId: cats[3].id,
          price: 120,
          costPrice: 85,
          stock: 30,
          emoji: '🦷',
          createdAt: now,
          updatedAt: now),
    ];
    for (final p in products) await _prodDao.insert(p);

    // ── Customers
    final customers = [
      CustomerModel(
          id: 'walk-in',
          name: 'Walk-in Customer',
          phone: '—',
          address: 'Walk-in',
          isActive: true,
          joinedDate: DateTime.now(),
          createdAt: now,
          updatedAt: now),
      CustomerModel(
          id: newId(),
          name: 'Ali Hassan',
          phone: '0312-3456789',
          address: 'House 12, Block B, PECHS, Karachi',
          kataBalance: 18500,
          totalSpent: 145000,
          totalVisits: 42,
          joinedDate: DateTime(2023, 3, 15),
          lastVisit: DateTime(2026, 4, 20),
          createdAt: now,
          updatedAt: now),
      CustomerModel(
          id: newId(),
          name: 'Fatima Bibi',
          phone: '0321-9876543',
          address: 'Flat 4C, Defence Phase 5, Karachi',
          kataBalance: 12000,
          totalSpent: 89000,
          totalVisits: 28,
          joinedDate: DateTime(2023, 7, 1),
          lastVisit: DateTime(2026, 4, 22),
          createdAt: now,
          updatedAt: now),
      CustomerModel(
          id: newId(),
          name: 'Tariq Bhai',
          phone: '0333-1112222',
          address: 'Shop 7, Burns Road, Karachi',
          kataBalance: 8200,
          totalSpent: 210000,
          totalVisits: 95,
          joinedDate: DateTime(2022, 1, 10),
          lastVisit: DateTime(2026, 4, 18),
          createdAt: now,
          updatedAt: now),
      CustomerModel(
          id: newId(),
          name: 'Zara Shop',
          phone: '0345-5556666',
          address: 'Plot 22, Gulshan-e-Iqbal, Karachi',
          kataBalance: 0,
          totalSpent: 55000,
          totalVisits: 18,
          joinedDate: DateTime(2024, 2, 20),
          lastVisit: DateTime(2026, 4, 25),
          createdAt: now,
          updatedAt: now),
    ];
    for (final c in customers) await _custDao.insert(c);

    // ── Expenses
    final expenses = [
      ExpenseModel(
          id: newId(),
          title: 'Ahmad (Cashier)',
          category: ExpenseCategory.salary,
          amount: 22000,
          date: DateTime(2026, 4, 30),
          recurrence: Recurrence.monthly,
          paidTo: 'Ahmad Raza',
          paymentMethod: 'Cash',
          createdAt: now,
          updatedAt: now),
      ExpenseModel(
          id: newId(),
          title: 'Bilal (Delivery)',
          category: ExpenseCategory.salary,
          amount: 18000,
          date: DateTime(2026, 4, 30),
          recurrence: Recurrence.monthly,
          paidTo: 'Bilal Khan',
          paymentMethod: 'EasyPaisa',
          createdAt: now,
          updatedAt: now),
      ExpenseModel(
          id: newId(),
          title: 'Usman (Helper)',
          category: ExpenseCategory.salary,
          amount: 12000,
          date: DateTime(2026, 4, 28),
          recurrence: Recurrence.monthly,
          paidTo: 'Usman Ali',
          paymentMethod: 'Cash',
          createdAt: now,
          updatedAt: now),
      ExpenseModel(
          id: newId(),
          title: 'Electricity Bill',
          category: ExpenseCategory.bill,
          amount: 8500,
          date: DateTime(2026, 4, 25),
          recurrence: Recurrence.monthly,
          paidTo: 'KESC',
          paymentMethod: 'Bank Transfer',
          createdAt: now,
          updatedAt: now),
      ExpenseModel(
          id: newId(),
          title: 'Shop Rent',
          category: ExpenseCategory.bill,
          amount: 35000,
          date: DateTime(2026, 4, 1),
          recurrence: Recurrence.monthly,
          paidTo: 'Landlord',
          paymentMethod: 'Cash',
          createdAt: now,
          updatedAt: now),
      ExpenseModel(
          id: newId(),
          title: 'Internet Bill',
          category: ExpenseCategory.bill,
          amount: 1800,
          date: DateTime(2026, 4, 10),
          recurrence: Recurrence.monthly,
          paidTo: 'PTCL',
          paymentMethod: 'Online',
          createdAt: now,
          updatedAt: now),
      ExpenseModel(
          id: newId(),
          title: 'Packaging Material',
          category: ExpenseCategory.other,
          amount: 2400,
          date: DateTime(2026, 4, 18),
          paidTo: 'Supplier',
          paymentMethod: 'Cash',
          createdAt: now,
          updatedAt: now),
      ExpenseModel(
          id: newId(),
          title: 'Repair — Fridge',
          category: ExpenseCategory.other,
          amount: 4500,
          date: DateTime(2026, 4, 12),
          paidTo: 'Mechanic',
          paymentMethod: 'Cash',
          createdAt: now,
          updatedAt: now),
    ];
    for (final e in expenses) await _expenseDao.insert(e);

    debugPrint('[DB] Seed complete ✅');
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
  Future<void> saveCustomer(CustomerModel c) => _custDao.insert(c);
  Future<void> updateCustomer(CustomerModel c) => _custDao.update(c);
  Future<void> deleteCustomer(String id) => _custDao.delete(id);

  // ── Sale operations ───────────────────────────────────────────────────────

  Future<void> completeSale({
    required SaleModel sale,
    required List<SaleItemModel> items,
    String? customerId,
  }) async {
    await _saleDao.completeSale(
        sale: sale, items: items, customerId: customerId);
    DatabaseHelper.instance.notifyChange('sales');
    DatabaseHelper.instance.notifyChange('customers'); // ← ADD
  }

  Future<String> nextInvoiceNumber() => _saleDao.nextInvoiceNumber();
  Future<List<SaleModel>> getSales({int limit = 50}) =>
      _saleDao.getAll(limit: limit);
  Future<List<SaleModel>> getSalesByDateRange(DateTime from, DateTime to) =>
      _saleDao.getByDateRange(from, to);
  Future<List<SaleItemModel>> getSaleItems(String saleId) =>
      _saleDao.getItemsForSale(saleId);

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
