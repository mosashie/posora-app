import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:posora/db/database_helper.dart';
import 'package:posora/db/database_services.dart';
import 'package:posora/src/controllers/auth/auth_controller.dart';

import 'package:posora/src/models/app_models.dart';
import 'package:posora/utils/utils.dart';

// ─── Sale with items ──────────────────────────────────────────────────────────

class SaleWithItems {
  final SaleModel sale;
  final List<SaleItemModel> items;
  final CustomerModel? customer;
  SaleWithItems({required this.sale, required this.items, this.customer});
}

/// One receipt that can take a return.
class ReturnCandidate {
  final SaleWithItems sw;

  /// How many of the scanned product this receipt sold / already took back
  /// (for an invoice-number lookup: all items together).
  final double sold;
  final double returned;
  const ReturnCandidate(this.sw, this.sold, this.returned);
  double get left => sold - returned;
}

/// Result of scanning (or typing) something on the Return screen.
class ReturnLookup {
  final ProductModel? product;
  final List<ReturnCandidate> candidates;
  final String message;
  const ReturnLookup(this.product, this.candidates, [this.message = '']);
}

// ─── Controller ───────────────────────────────────────────────────────────────

class SalesController extends GetxController {
  final _db = DatabaseService.instance;
  StreamSubscription<String>? _sub;

  final sales = <SaleWithItems>[].obs;
  final searchQuery = ''.obs;
  final filterMethod = 'All'.obs;
  final selectedDate = Rxn<DateTime>();
  final isLoading = false.obs;
  final selectedSale = Rxn<SaleWithItems>();

  final searchController = TextEditingController();

  final paymentMethods = ['All', 'Cash', 'Online', 'Kata', 'Split'];

  @override
  void onInit() {
    super.onInit();
    load();
    // Auto-reload when new sales are added
    _sub = _db.onDataChange.listen((table) {
      if (table == 'sales') load();
    });
  }

  @override
  void onClose() {
    _sub?.cancel();
    searchController.dispose();
    super.onClose();
  }

  Future<void> load() async {
    isLoading.value = true;
    try {
      final rawSales = await _db.getSales(limit: 500);
      final customers = await _db.getCustomers();
      final custMap = {for (final c in customers) c.id: c};

      final list = <SaleWithItems>[];
      for (final s in rawSales) {
        final items = await _db.getSaleItems(s.id);
        list.add(SaleWithItems(
          sale: s,
          items: items,
          customer: s.customerId != null ? custMap[s.customerId] : null,
        ));
      }
      sales.assignAll(list);
    } finally {
      isLoading.value = false;
    }
  }

  // ── Filtered list ─────────────────────────────────────────────────────────

  List<SaleWithItems> get filtered {
    var list = sales.toList();

    if (filterMethod.value != 'All') {
      list = list
          .where((s) => s.sale.paymentMethod == filterMethod.value)
          .toList();
    }

    if (selectedDate.value != null) {
      final d = selectedDate.value!;
      list = list
          .where((s) =>
              s.sale.createdAt.year == d.year &&
              s.sale.createdAt.month == d.month &&
              s.sale.createdAt.day == d.day)
          .toList();
    }

    if (searchQuery.value.isNotEmpty) {
      final q = searchQuery.value.toLowerCase();
      list = list
          .where((s) =>
              s.sale.invoiceNo.toLowerCase().contains(q) ||
              (s.customer?.name.toLowerCase().contains(q) ?? false) ||
              s.items.any((i) => i.productName.toLowerCase().contains(q)))
          .toList();
    }

    return list;
  }

  // ── Totals ────────────────────────────────────────────────────────────────

  double get totalRevenue => filtered.fold(0, (s, x) => s + x.sale.total);
  int get totalSalesCount => filtered.length;
  double get totalCash => filtered
      .where((s) => s.sale.paymentMethod == 'Cash')
      .fold(0, (s, x) => s + x.sale.total);
  double get totalOnline => filtered
      .where((s) => s.sale.paymentMethod == 'Online')
      .fold(0, (s, x) => s + x.sale.total);
  double get totalKata => filtered
      .where((s) => s.sale.paymentMethod == 'Kata')
      .fold(0, (s, x) => s + x.sale.total);

  // ── Top selling products (across filtered sales) ──────────────────────────

  List<Map<String, dynamic>> get topProducts {
    final map = <String, Map<String, dynamic>>{};
    for (final sw in filtered) {
      for (final item in sw.items) {
        if (!map.containsKey(item.productId)) {
          map[item.productId] = {
            'id': item.productId,
            'name': item.productName,
            'qty': 0,
            'revenue': 0.0,
          };
        }
        map[item.productId]!['qty'] += item.quantity;
        map[item.productId]!['revenue'] += item.subtotal;
      }
    }
    final list = map.values.toList()
      ..sort(
          (a, b) => (b['revenue'] as double).compareTo(a['revenue'] as double));
    return list.take(10).toList();
  }

  Future<Map<String, double>> returnedQty(String invoiceNo) =>
      _db.getReturnedQty(invoiceNo);

  // ── Return by scan ────────────────────────────────────────────────────────

  /// A scanned barcode (or a typed invoice number) → the receipts it was
  /// sold on, newest first, with how much of it can still be returned.
  Future<ReturnLookup> lookupForReturn(String raw) async {
    final code = raw.trim();
    if (code.isEmpty) return const ReturnLookup(null, [], '');
    try {
      final customers = await _db.getCustomers();
      final custMap = {for (final c in customers) c.id: c};

      Future<ReturnCandidate?> build(SaleModel s, String? productId) async {
        final items = await _db.getSaleItems(s.id);
        final returned = await _db.getReturnedQty(s.invoiceNo);
        double sold = 0, back = 0;
        for (final i in items) {
          if (productId != null && i.productId != productId) continue;
          if (i.quantity > 0) sold += i.quantity;
        }
        final ids = {
          for (final i in items)
            if (productId == null || i.productId == productId) i.productId
        };
        for (final id in ids) {
          back += returned[id] ?? 0;
        }
        if (sold <= 0) return null;
        return ReturnCandidate(
            SaleWithItems(
                sale: s,
                items: items,
                customer: s.customerId != null ? custMap[s.customerId] : null),
            sold,
            back);
      }

      final product = await _db.findProductForScan(code);
      if (product != null) {
        final rows = await _db.getSalesWithProduct(product.id);
        final list = <ReturnCandidate>[];
        for (final s in rows) {
          final c = await build(s, product.id);
          if (c != null) list.add(c);
        }
        return ReturnLookup(
            product,
            list,
            list.isEmpty
                ? '${product.name} has not been sold yet (no receipt found).'
                : '');
      }

      // not a product → maybe an invoice number
      final sale = await _db.getSaleByInvoiceNo(code);
      if (sale != null && sale.total >= 0) {
        final c = await build(sale, null);
        if (c != null) return ReturnLookup(null, [c]);
      }
      return ReturnLookup(null, const [], 'Nothing found for "$code".');
    } catch (e) {
      return ReturnLookup(null, const [], 'Error: $e');
    }
  }

  // ── Return / Refund ───────────────────────────────────────────────────────

  /// Process a return for a sale.
  /// [returnItems] maps productId → qty to return.
  /// Restocks products and creates a refund record.
  Future<void> processReturn({
    required SaleWithItems saleWithItems,
    required Map<String, int> returnItems, // productId → qty to return
    required String reason,
    required String refundMethod,
  }) async {
    if (returnItems.isEmpty) return;

    // Calculate refund amount
    double refundAmount = 0;
    for (final item in saleWithItems.items) {
      final returnQty = returnItems[item.productId] ?? 0;
      if (returnQty > 0) {
        refundAmount += item.unitPrice * returnQty;
      }
    }

    final originalSale = saleWithItems.sale;

    // Guard: never return more than was sold minus what was already returned
    // on earlier returns of this same invoice.
    final alreadyReturned = await _db.getReturnedQty(originalSale.invoiceNo);
    for (final entry in returnItems.entries) {
      if (entry.value <= 0) continue;
      final sold = saleWithItems.items
          .where((i) => i.productId == entry.key)
          .fold<double>(0, (s, i) => s + i.quantity);
      final left = sold - (alreadyReturned[entry.key] ?? 0);
      if (entry.value > left + 0.0001) {
        final name = saleWithItems.items
                .firstWhereOrNull((i) => i.productId == entry.key)
                ?.productName ??
            'item';
        Get.snackbar('❌ Cannot return',
            '$name: only ${left < 0 ? 0 : left} left to return on this invoice.',
            backgroundColor: const Color(0xFF2A1A1A),
            colorText: const Color(0xFFFF4D6A));
        return;
      }
    }

    // Apply proportional discount if any
    if (originalSale.discountPct > 0) {
      refundAmount *= (1 - originalSale.discountPct / 100);
    }

    try {
      // 1. Restock products — use atomic SQL increment (no read-then-write race)
      final db = await DatabaseHelper.instance.database;
      for (final entry in returnItems.entries) {
        if (entry.value > 0) {
          await db.rawUpdate(
            'UPDATE products SET stock = stock + ?, updated_at = ? WHERE id = ?',
            [entry.value, DateTime.now().toIso8601String(), entry.key],
          );
        }
      }

      // 2. Create refund sale record
      final refundId = newId();
      // Unique per return (RET-INV-1001, RET-INV-1001-2, …). invoice_no is
      // UNIQUE and sales are saved with REPLACE, so a fixed name made a 2nd
      // return silently overwrite the 1st one's record.
      final refundInvoice = await _db.nextReturnInvoiceNo(originalSale.invoiceNo);
      final refundSale = SaleModel(
        id: refundId,
        invoiceNo: refundInvoice,
        customerId: originalSale.customerId,
        subtotal: -refundAmount,
        discountPct: 0,
        discountAmount: 0,
        taxPct: 0,
        taxAmount: 0,
        total: -refundAmount,
        cashReceived: 0,
        change: 0,
        paymentMethod: refundMethod,
        note: 'Return from ${originalSale.invoiceNo}. Reason: $reason',
        createdAt: DateTime.now(),
        userId: Get.isRegistered<AuthController>() ? AuthController.to.userId : '',
        userName:
            Get.isRegistered<AuthController>() ? AuthController.to.userName : '',
      );

      final refundSaleItems =
          returnItems.entries.where((e) => e.value > 0).map((e) {
        final orig =
            saleWithItems.items.firstWhereOrNull((i) => i.productId == e.key);
        return SaleItemModel(
          id: newId(),
          saleId: refundId,
          productId: e.key,
          productName: orig?.productName ?? '',
          unitPrice: orig?.unitPrice ?? 0,
          quantity: -e.value.toDouble(), // negative = return
          subtotal: -((orig?.unitPrice ?? 0) * e.value),
          costPrice: orig?.costPrice ?? 0, // same cost as the original sale
        );
      }).toList();

      await _db.completeSale(
        sale: refundSale,
        items: refundSaleItems,
        customerId: originalSale.customerId,
      );

      // Notify all screens to refresh (POS stock, products list, reports)
      DatabaseHelper.instance.notifyChange('sales');
      DatabaseHelper.instance.notifyChange('products');

      // 3. Add to local list
      final sw = SaleWithItems(
        sale: refundSale,
        items: refundSaleItems,
        customer: saleWithItems.customer,
      );
      sales.insert(0, sw);

      Get.snackbar(
        '✅ Return Processed',
        'Rs ${refundAmount.toStringAsFixed(0)} refunded via $refundMethod',
        backgroundColor: const Color(0xFF0D2E1F),
        colorText: const Color(0xFF00C896),
        duration: const Duration(seconds: 3),
      );
    } catch (e) {
      Get.snackbar('❌ Error', e.toString(),
          backgroundColor: const Color(0xFF2A1A1A),
          colorText: const Color(0xFFFF4D6A));
    }
  }

  // _getUpdatedStock removed — now using atomic SQL stock + qty directly

  void clearDateFilter() => selectedDate.value = null;
}
