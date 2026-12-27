import 'dart:async';

import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:posora/db/database_services.dart';
import 'package:posora/db/database_services.dart';
import 'package:posora/src/models/app_models.dart';
import 'package:posora/utils/utils.dart';

export 'package:posora/src/models/app_models.dart'
    show CustomerModel, KataPaymentModel, TransactionType;

StreamSubscription<String>? _sub;

class CustomerController extends GetxController {
  final _db = DatabaseService.instance;

  final customers = <CustomerModel>[].obs;
  final searchQuery = ''.obs;
  final filterStatus = 'All'.obs;
  final sortBy = 'Name'.obs;
  final selectedCustomer = Rxn<CustomerModel>();
  final isLoading = false.obs;

  final searchController = TextEditingController();

  @override
  void onInit() {
    super.onInit();
    load();
    _sub = _db.onDataChange.listen((table) {
      // ← ADD
      if (table == 'customers' || table == 'kata_payments') load();
    });
  }

  Future<void> load() async {
    isLoading.value = true;
    try {
      final list = await _db.getCustomers();
      customers.assignAll(list);
    } finally {
      isLoading.value = false;
    }
  }

  List<CustomerModel> get filteredCustomers {
    var list = customers.toList();
    if (filterStatus.value == 'Kata Due')
      list = list.where((c) => c.kataBalance > 0).toList();
    if (filterStatus.value == 'Credit')
      list = list.where((c) => c.kataBalance < 0).toList();
    if (filterStatus.value == 'Clear')
      list = list.where((c) => c.kataBalance == 0).toList();
    if (searchQuery.value.isNotEmpty) {
      final q = searchQuery.value.toLowerCase();
      list = list
          .where((c) => c.name.toLowerCase().contains(q) || c.phone.contains(q))
          .toList();
    }
    switch (sortBy.value) {
      case 'Balance':
        list.sort((a, b) => b.kataBalance.compareTo(a.kataBalance));
        break;
      case 'Visits':
        list.sort((a, b) => b.totalVisits.compareTo(a.totalVisits));
        break;
      case 'Recent':
        list.sort((a, b) => (b.lastVisit ?? DateTime(2000))
            .compareTo(a.lastVisit ?? DateTime(2000)));
        break;
      default:
        list.sort((a, b) => a.name.compareTo(b.name));
    }
    return list;
  }

  double get totalKata => customers.fold(0, (s, c) => s + c.debtAmount);
  double get totalCredit => customers.fold(0, (s, c) => s + c.creditAmount);
  int get kataCount => customers.where((c) => c.kataBalance > 0).length;
  int get creditCount => customers.where((c) => c.kataBalance < 0).length;
  String generateId() => newId();

  Future<void> addCustomer(CustomerModel c) async {
    await _db.saveCustomer(c);
    // the reload triggered by the save may already have added it
    if (!customers.any((x) => x.id == c.id)) customers.add(c);
    _snack('✅ Added', '"${c.name}" added', const Color(0xFF0D2E1F),
        const Color(0xFF00C896));
  }

  Future<void> updateCustomer(CustomerModel updated) async {
    await _db.updateCustomer(updated);
    final idx = customers.indexWhere((c) => c.id == updated.id);
    if (idx != -1) {
      customers[idx] = updated;
      customers.refresh();
    }
    if (selectedCustomer.value?.id == updated.id)
      selectedCustomer.value = updated;
    _snack('✅ Updated', '"${updated.name}" saved', const Color(0xFF0D2E1F),
        const Color(0xFF00C896));
  }

  Future<void> deleteCustomer(String id) async {
    final name = customers.firstWhereOrNull((c) => c.id == id)?.name ?? '';
    await _db.deleteCustomer(id);
    customers.removeWhere((c) => c.id == id);
    if (selectedCustomer.value?.id == id) selectedCustomer.value = null;
    _snack('🗑 Deleted', '"$name" removed', const Color(0xFF2A1A1A),
        const Color(0xFFFF4D6A));
  }

  /// Record a payment from customer.
  /// If amount > outstanding kata, the excess becomes a credit (store owes customer).
  /// New kataBalance = old - amount (can go negative = credit)
  Future<void> recordPayment(
      String customerId, double amount, String method, String note) async {
    // ← CHANGED: recordKataPayment ADDS to balance; this one SUBTRACTS
    await _db.recordKataPaymentReturn(
        customerId: customerId, amount: amount, method: method, note: note);

    final idx = customers.indexWhere((c) => c.id == customerId);
    if (idx != -1) {
      final old = customers[idx];
      final newBal = old.kataBalance - amount; // goes negative = credit
      final updated = old.copyWith(kataBalance: newBal);
      customers[idx] = updated;
      customers.refresh();
      if (selectedCustomer.value?.id == customerId)
        selectedCustomer.value = updated;
    }

    final bal =
        customers.firstWhereOrNull((c) => c.id == customerId)?.kataBalance ?? 0;
    if (bal < 0) {
      _snack(
          '💚 Credit Added',
          'Rs ${bal.abs().toStringAsFixed(0)} credit stored for customer',
          const Color(0xFF0D2E1F),
          const Color(0xFF00C896));
    } else {
      _snack('✅ Payment', 'Rs ${amount.toStringAsFixed(0)} recorded',
          const Color(0xFF0D2E1F), const Color(0xFF00C896));
    }
  }

  /// Update only the kata_limit for a customer (called from edit dialog)
  Future<void> updateKataLimit(String customerId, double limit) async {
    final idx = customers.indexWhere((c) => c.id == customerId);
    if (idx == -1) return;
    final updated = customers[idx].copyWith(kataLimit: limit);
    await _db.updateCustomer(updated);
    customers[idx] = updated;
    customers.refresh();
    if (selectedCustomer.value?.id == customerId)
      selectedCustomer.value = updated;
    _snack(
        '✅ Limit Updated',
        limit > 0
            ? 'Kata limit set to Rs ${limit.toStringAsFixed(0)}'
            : 'Kata limit removed (unlimited)',
        const Color(0xFF0D2E1F),
        const Color(0xFF00C896));
  }

  /// Check if adding [amount] to customer's kata would exceed their limit.
  /// Returns null if OK, or an error message if blocked.
  String? checkKataLimit(String customerId, double amount) {
    final c = customers.firstWhereOrNull((c) => c.id == customerId);
    if (c == null) return null;
    if (c.kataLimit <= 0) return null; // no limit set
    if (c.hasCredit) return null; // has credit, freely use it
    if (c.wouldExceedLimit(amount)) {
      final remaining = c.kataRemaining;
      return 'Kata limit Rs ${_fmt(c.kataLimit)} reached.\n'
          'Remaining: Rs ${_fmt(remaining)}\n'
          'This sale: Rs ${_fmt(amount)}';
    }
    return null;
  }

  void openDetail(CustomerModel c) => selectedCustomer.value = c;

  void _snack(String t, String m, Color bg, Color fg) => Get.snackbar(t, m,
      backgroundColor: bg, colorText: fg, duration: const Duration(seconds: 2));

  Future<List<KataPaymentModel>> loadTransactions(String customerId) async =>
      _db.getKataByCustomer(customerId);
  Future<List<SaleItemModel>> loadSaleItems(String saleId) =>
      _db.getSaleItems(saleId);
  String _fmt(double v) {
    if (v >= 1000)
      return '${v ~/ 1000},${(v % 1000).toStringAsFixed(0).padLeft(3, '0')}';
    return v.toStringAsFixed(0);
  }

  @override
  void onClose() {
    _sub?.cancel(); // ← ADD
    searchController.dispose();
    super.onClose();
  }
}

// ─── Compatibility aliases ────────────────────────────────────────────────────
typedef Customer = CustomerModel;
typedef CustomerTransaction = KataPaymentModel;

extension KataPaymentModelCompat on KataPaymentModel {
  String get invoiceNo => saleId ?? '';
  List get items => const [];
  DateTime get date => createdAt;
}
