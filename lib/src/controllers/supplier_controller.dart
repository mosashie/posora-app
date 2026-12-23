import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:posora/db/database_helper.dart';
import 'package:posora/db/supplier_dao.dart';
import 'package:posora/src/models/purchase_order_models.dart';
import 'package:posora/src/models/supplier_models.dart';
import 'package:posora/utils/utils.dart';
import 'package:posora/db/purchase_order_dao.dart';

class SupplierController extends GetxController {
  late final SupplierDao _dao;
  late final PurchaseOrderDao _poDao;

  final suppliers = <SupplierModel>[].obs;
  final isLoading = false.obs;
  final searchQuery = ''.obs;
  final sortBy = 'Name'.obs;
  final filterStatus = 'All'.obs;
  final selectedSupplier = Rxn<SupplierModel>();

  final searchController = TextEditingController();

  @override
  void onInit() {
    super.onInit();
    _initDao();
  }

  Future<void> _initDao() async {
    final db = await DatabaseHelper.instance.database;
    _dao = SupplierDao(db);
    _poDao = PurchaseOrderDao(db);
    await load();
  }

  Future<void> load() async {
    isLoading.value = true;
    try {
      final list = await _dao.getAll();
      suppliers.assignAll(list);
    } finally {
      isLoading.value = false;
    }
  }

  // ── Derived ───────────────────────────────────────────────────────────────

  List<SupplierModel> get filteredSuppliers {
    var list = suppliers.toList();
    if (filterStatus.value == 'Outstanding')
      list = list.where((s) => s.balance > 0).toList();
    if (filterStatus.value == 'Clear')
      list = list.where((s) => s.balance <= 0).toList();
    if (searchQuery.value.isNotEmpty) {
      final q = searchQuery.value.toLowerCase();
      list = list
          .where((s) =>
              s.name.toLowerCase().contains(q) ||
              s.phone.contains(q) ||
              s.company.toLowerCase().contains(q))
          .toList();
    }
    switch (sortBy.value) {
      case 'Balance':
        list.sort((a, b) => b.balance.compareTo(a.balance));
        break;
      case 'Billed':
        list.sort((a, b) => b.totalBilled.compareTo(a.totalBilled));
        break;
      default:
        list.sort((a, b) => a.name.compareTo(b.name));
    }
    return list;
  }

  double get totalOutstanding =>
      suppliers.fold(0, (s, x) => s + x.balance.clamp(0, double.infinity));
  double get totalBilled => suppliers.fold(0, (s, x) => s + x.totalBilled);
  double get totalPaid => suppliers.fold(0, (s, x) => s + x.totalPaid);
  int get outstandingCount => suppliers.where((s) => s.balance > 0).length;
  String generateId() => newId();

  // ── CRUD ──────────────────────────────────────────────────────────────────

  Future<void> addSupplier(SupplierModel s) async {
    await _dao.save(s);
    suppliers.add(s);
    _snack('✅ Added', '"${s.name}" added', const Color(0xFF0D2E1F),
        const Color(0xFF00C896));
  }

  Future<void> updateSupplier(SupplierModel updated) async {
    await _dao.update(updated);
    final idx = suppliers.indexWhere((s) => s.id == updated.id);
    if (idx != -1) {
      suppliers[idx] = updated;
      suppliers.refresh();
    }
    if (selectedSupplier.value?.id == updated.id)
      selectedSupplier.value = updated;
    _snack('✅ Updated', '"${updated.name}" saved', const Color(0xFF0D2E1F),
        const Color(0xFF00C896));
  }

  Future<void> deleteSupplier(String id) async {
    final name = suppliers.firstWhereOrNull((s) => s.id == id)?.name ?? '';
    await _dao.delete(id);
    suppliers.removeWhere((s) => s.id == id);
    if (selectedSupplier.value?.id == id) selectedSupplier.value = null;
    _snack('🗑 Deleted', '"$name" removed', const Color(0xFF2A1A1A),
        const Color(0xFFFF4D6A));
  }

  // ── Bill / Payment ────────────────────────────────────────────────────────

  Future<void> recordBill({
    required String supplierId,
    required double amount,
    required String reference,
    required String note,
  }) async {
    await _dao.addBill(
      id: newId(),
      supplierId: supplierId,
      amount: amount,
      reference: reference,
      note: note,
      createdAt: DateTime.now(),
    );
    await _refreshOne(supplierId);
    _snack('📋 Bill Added', 'Rs ${amount.toStringAsFixed(0)} bill recorded',
        const Color(0xFF2A1A1A), const Color(0xFFFF8C42));
  }

  Future<void> recordPayment({
    required String supplierId,
    required double amount,
    required String paymentMethod,
    required String reference,
    required String note,
  }) async {
    await _dao.addPayment(
      id: newId(),
      supplierId: supplierId,
      amount: amount,
      paymentMethod: paymentMethod,
      reference: reference,
      note: note,
      createdAt: DateTime.now(),
    );
    await _refreshOne(supplierId);
    _snack('✅ Payment Made', 'Rs ${amount.toStringAsFixed(0)} paid to supplier',
        const Color(0xFF0D2E1F), const Color(0xFF00C896));
  }

  Future<void> _refreshOne(String supplierId) async {
    final list = await _dao.getAll();
    suppliers.assignAll(list);
    final fresh = suppliers.firstWhereOrNull((s) => s.id == supplierId);
    if (fresh != null && selectedSupplier.value?.id == supplierId)
      selectedSupplier.value = fresh;
  }

  Future<List<SupplierPaymentModel>> loadTransactions(String supplierId) =>
      _dao.getTransactions(supplierId);

  void openDetail(SupplierModel s) => selectedSupplier.value = s;

  // ── Product ↔ Supplier link methods ──────────────────────────────────────

  /// Get all products linked to a supplier (with supplier cost price)
  Future<List<Map<String, dynamic>>> getProductsForSupplier(
          String supplierId) =>
      _dao.getProductsForSupplier(supplierId);

  /// Get all supplier IDs linked to a product
  Future<List<String>> getSupplierIdsForProduct(String productId) =>
      _dao.getSupplierIdsForProduct(productId);

  /// Link a product to this supplier
  Future<void> linkProduct({
    required String productId,
    required String supplierId,
    double costPrice = 0,
    bool isPrimary = false,
  }) async {
    await _dao.linkProduct(
        productId: productId,
        supplierId: supplierId,
        costPrice: costPrice,
        isPrimary: isPrimary);
    _snack('🔗 Linked', 'Product linked to supplier', const Color(0xFF0D2E1F),
        const Color(0xFF00C896));
  }

  /// Remove product-supplier link
  Future<void> unlinkProduct(String productId, String supplierId) async {
    await _dao.unlinkProduct(productId, supplierId);
    _snack('🔗 Unlinked', 'Product removed from supplier',
        const Color(0xFF2A1A1A), const Color(0xFFFF8C42));
  }

  /// Set primary supplier for a product
  Future<void> setPrimarySupplier(String productId, String supplierId) =>
      _dao.setPrimarySupplier(productId, supplierId);
  // ── Purchase orders ───────────────────────────────────────────────────────

  final orders = <PurchaseOrderWithItems>[].obs;
  final orderFilter = Rxn<OrderStatus>(); // null = All
  final ordersLoading = false.obs;

  Future<void> loadOrders({String? supplierId}) async {
    ordersLoading.value = true;
    try {
      final list = await _poDao.getOrdersWithItems(
          supplierId: supplierId, status: orderFilter.value);
      orders.assignAll(list);
    } finally {
      ordersLoading.value = false;
    }
  }

  Future<String> nextOrderNo() => _poDao.nextOrderNo();

  Future<double> openOrdersValue({String? supplierId}) =>
      _poDao.openOrdersValue(supplierId: supplierId);

  Future<Map<OrderStatus, int>> orderStatusCounts({String? supplierId}) =>
      _poDao.statusCounts(supplierId: supplierId);

  /// Create an order. Stock and supplier balance stay untouched until received.
  Future<void> createOrder({
    required String supplierId,
    required List<PurchaseOrderItemModel> items,
    DateTime? expectedAt,
    String note = '',
  }) async {
    final orderId = newId();
    final orderNo = await _poDao.nextOrderNo();
    final total = items.fold<double>(0, (s, i) => s + i.subtotal);

    final stamped = items
        .map((i) => PurchaseOrderItemModel(
            id: newId(),
            orderId: orderId,
            productId: i.productId,
            productName: i.productName,
            unit: i.unit,
            qty: i.qty,
            costPrice: i.costPrice,
            subtotal: i.subtotal))
        .toList();

    await _poDao.createOrder(
      order: PurchaseOrderModel(
        id: orderId,
        supplierId: supplierId,
        orderNo: orderNo,
        status: OrderStatus.pending,
        total: total,
        note: note,
        createdAt: DateTime.now(),
        expectedAt: expectedAt,
      ),
      items: stamped,
    );

    await loadOrders(supplierId: supplierId);
    _snack('📋 Order Placed', '$orderNo · Rs ${total.toStringAsFixed(0)}',
        const Color(0xFF2A1E00), const Color(0xFFFFB020));
  }

  /// pending → shipped, or cancel. Use receiveOrder() for received.
  Future<void> setOrderStatus(String orderId, OrderStatus status,
      {String? supplierId}) async {
    if (status == OrderStatus.received) return;
    await _poDao.setStatus(orderId, status);
    await loadOrders(supplierId: supplierId);
    _snack('${status.emoji} ${status.label}', 'Order updated',
        const Color(0xFF1C2333), const Color(0xFFE8EAF0));
  }

  Future<void> setOrderExpectedDate(String orderId, DateTime? date,
      {String? supplierId}) async {
    await _poDao.setExpectedDate(orderId, date);
    await loadOrders(supplierId: supplierId);
  }

  /// Receive: stock goes up, a bill is raised on the supplier.
  Future<void> receiveOrder(String orderId,
      {Map<String, double>? receivedQtys, String? supplierId}) async {
    final billed = await _poDao.receiveOrder(
        orderId: orderId, billId: newId(), receivedQtys: receivedQtys);

    await load();
    await loadOrders(supplierId: supplierId);
    DatabaseHelper.instance.notifyChange('products');

    _snack(
        '✅ Order Received',
        'Stock updated · Rs ${billed.toStringAsFixed(0)} billed',
        const Color(0xFF0D2E1F),
        const Color(0xFF00C896));
  }

  Future<void> deleteOrder(String orderId, {String? supplierId}) async {
    await _poDao.deleteOrder(orderId);
    await loadOrders(supplierId: supplierId);
    _snack('🗑 Deleted', 'Order removed', const Color(0xFF2A1A1A),
        const Color(0xFFFF4D6A));
  }

  // ── Supplier comparison ───────────────────────────────────────────────────

  Future<List<SupplierOption>> getSupplierOptions(String productId) =>
      _poDao.getSupplierOptions(productId);

  Future<SupplierOption?> bestSupplierFor(String productId) =>
      _poDao.bestSupplierFor(productId);

  Future<List<Map<String, dynamic>>> reorderSuggestions() =>
      _poDao.reorderSuggestions();

  void _snack(String t, String m, Color bg, Color fg) => Get.snackbar(t, m,
      backgroundColor: bg, colorText: fg, duration: const Duration(seconds: 2));

  @override
  void onClose() {
    searchController.dispose();
    super.onClose();
  }
}
