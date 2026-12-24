import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:posora/db/database_services.dart';
import 'package:posora/src/controllers/auth/auth_controller.dart';
import 'package:posora/src/models/user_model.dart';
import 'package:posora/src/models/app_models.dart';
import 'package:posora/src/controllers/customer_controller.dart'
    show CustomerController;
import 'package:posora/utils/utils.dart';

// ─── Cart item ────────────────────────────────────────────────────────────────

class CartItem {
  final ProductModel product;
  double quantity; // ← CHANGED: was int, supports 0.5 kg / 2.25 kg etc.
  double discount;
  double? customPrice; // ← NEW: override price for this sale only

  CartItem(
      {required this.product,
      this.quantity = 1,
      this.discount = 0,
      this.customPrice});

  double get effectivePrice => customPrice ?? product.price; // ← NEW
  double get subtotal =>
      effectivePrice * quantity * (1 - discount / 100); // ← CHANGED

  // ← NEW: "0.5" not "0.500", "2" not "2.0"
  String get qtyLabel => fmtQty(quantity);

  // ← NEW: "0.5 kg" / "3 pcs"
  String get qtyWithUnit => '$qtyLabel ${product.unit}';
}

// ─── Checkout type ────────────────────────────────────────────────────────────

enum CheckoutType { cash, online, kata }

// ─── Controller ───────────────────────────────────────────────────────────────

class PosController extends GetxController {
  final _db = DatabaseService.instance;
  StreamSubscription<String>? _stockSub;

  // ── Data ─────────────────────────────────────────────────────────────────
  final allProducts = <ProductModel>[].obs;
  final allCategories = <CategoryModel>[].obs;
  final customers = <CustomerModel>[].obs;
  final isLoading = false.obs;

  // ── Cart ─────────────────────────────────────────────────────────────────
  final cart = <CartItem>[].obs;
  final selectedCategory = 'All'.obs;
  final searchQuery = ''.obs;
  final selectedCustomer = Rxn<CustomerModel>();
  final globalDiscount = 0.0.obs;
  final taxEnabled = false.obs;
  final taxRate = 17.0.obs;
  final heldOrders = <List<CartItem>>[].obs;
  final lastInvoiceNo = ''.obs;

  // ── Customers ─────────────────────────────────────────────────────────────
  final customerSearch = ''.obs;

  // ── Checkout state ────────────────────────────────────────────────────────
  final showPaymentModal = false.obs;
  final showCustomerModal = false.obs;
  final showReceiptModal = false.obs;
  final showNumpad = false.obs;
  final checkoutType = CheckoutType.cash.obs;
  final cashReceived = 0.0.obs;
  final kataAmount = 0.0.obs;
  final numpadTarget = ''.obs;
  final numpadValue = ''.obs;
  final lastSale = Rxn<SaleModel>();
  final lastSaleItems = <SaleItemModel>[].obs;

  // ── Weight entry modal ────────────────────────────────────────────────────
  // ← NEW: set when a weighted product (kg/g/ltr) is tapped
  final showWeightModal = false.obs;
  final weightProduct = Rxn<ProductModel>();
  final weightByAmount = false.obs; // false = enter kg, true = enter Rs
  final weightInput = ''.obs;

  // ── Scanner ───────────────────────────────────────────────────────────────
  final barcodeBuffer = ''.obs;

  // ── Text controllers ──────────────────────────────────────────────────────
  final searchController = TextEditingController();
  final customerSearchController = TextEditingController();

  static const _walkInId = 'walk-in';

  @override
  void onInit() {
    super.onInit();
    loadData();
    _stockSub = _db.onDataChange.listen((table) {
      if (table == 'products' || table == 'sales') refreshProducts();
    });
  }

  @override
  void onClose() {
    _stockSub?.cancel();
    searchController.dispose();
    customerSearchController.dispose();
    super.onClose();
  }

  // ── Load data from DB ─────────────────────────────────────────────────────

  Future<void> loadData() async {
    isLoading.value = true;
    try {
      final prods = await _db.getProducts(activeOnly: true);
      final cats = await _db.getCategories();
      final custs = await _db.getCustomers(activeOnly: true);
      allProducts.assignAll(prods);
      allCategories.assignAll(cats);
      final walkIn = custs.firstWhereOrNull((c) => c.id == _walkInId) ??
          CustomerModel(
              id: _walkInId,
              name: 'Walk-in Customer',
              phone: '—',
              isActive: true,
              joinedDate: DateTime.now(),
              createdAt: DateTime.now(),
              updatedAt: DateTime.now());
      customers.assignAll([walkIn, ...custs.where((c) => c.id != _walkInId)]);
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> refreshProducts() async {
    final prods = await _db.getProducts(activeOnly: true);
    allProducts.assignAll(prods);
  }

  // ── Derived lists ─────────────────────────────────────────────────────────

  List<String> get categories => ['All', ...allCategories.map((c) => c.name)];

  List<ProductModel> get filteredProducts {
    var list = allProducts.toList();
    if (selectedCategory.value != 'All') {
      final catId = allCategories
          .firstWhereOrNull((c) => c.name == selectedCategory.value)
          ?.id;
      if (catId != null)
        list = list.where((p) => p.categoryId == catId).toList();
    }
    if (searchQuery.value.isNotEmpty) {
      final q = searchQuery.value.toLowerCase();
      list = list.where((p) => p.name.toLowerCase().contains(q)).toList();
    }
    return list;
  }

  List<CustomerModel> get filteredCustomers {
    if (customerSearch.value.isEmpty) return customers.toList();
    final q = customerSearch.value.toLowerCase();
    return customers
        .where((c) => c.name.toLowerCase().contains(q) || c.phone.contains(q))
        .toList();
  }

  // ── Totals ────────────────────────────────────────────────────────────────

  double get subtotal => cart.fold(0, (s, i) => s + i.subtotal);
  double get discountAmount => subtotal * globalDiscount.value / 100;
  double get afterDiscount => subtotal - discountAmount;
  double get taxAmount =>
      taxEnabled.value ? afterDiscount * taxRate.value / 100 : 0;
  double get total => afterDiscount + taxAmount;

  // ← CHANGED: number of distinct lines (0.5 kg + 2 pcs can't be summed)
  int get totalItems => cart.length;

  // ← NEW: summed quantity, only meaningful for same-unit carts
  double get totalQty => cart.fold(0.0, (s, i) => s + i.quantity);

  double get cashPortion => (total - kataAmount.value).clamp(0, total);
  double get change => cashReceived.value - cashPortion;

  // ── Weighted product helpers ──────────────────────────────────────────────

  /// Rs 200 at Rs 100/kg → 2.0 kg
  double qtyFromAmount(ProductModel p, double amount) {
    if (p.price <= 0) return 0;
    return amount / p.price;
  }

  /// 0.5 kg at Rs 100/kg → Rs 50
  double amountFromQty(ProductModel p, double qty) => qty * p.price;

  /// Open the kg / Rs entry sheet for a weighted product
  void openWeightModal(ProductModel p, {bool byAmount = false}) {
    weightProduct.value = p;
    weightByAmount.value = byAmount;
    weightInput.value = '';
    showWeightModal.value = true;
  }

  void closeWeightModal() {
    showWeightModal.value = false;
    weightProduct.value = null;
    weightInput.value = '';
  }

  /// Live preview inside the weight modal
  double get weightPreviewQty {
    final p = weightProduct.value;
    if (p == null) return 0;
    final v = double.tryParse(weightInput.value) ?? 0;
    return weightByAmount.value ? qtyFromAmount(p, v) : v;
  }

  double get weightPreviewAmount {
    final p = weightProduct.value;
    if (p == null) return 0;
    return amountFromQty(p, weightPreviewQty);
  }

  /// Confirm the weight modal → add to cart
  void confirmWeight() {
    final p = weightProduct.value;
    if (p == null) return;
    final qty = weightPreviewQty;
    if (qty <= 0) {
      Get.snackbar('⚠️ Enter Quantity', 'Enter a weight or amount first',
          backgroundColor: const Color(0xFF2A1E00),
          colorText: const Color(0xFFFFB020),
          duration: const Duration(seconds: 2));
      return;
    }
    addToCart(p, qty: qty, replace: true);
    closeWeightModal();
  }

  // ── Cart actions ──────────────────────────────────────────────────────────

  /// [qty] defaults to 1 for piece items. For weighted items the weight
  /// modal passes the exact amount. [replace] overwrites instead of adding.
  void addToCart(ProductModel product, {double qty = 1, bool replace = false}) {
    // ── ADDED: block expired products ─────────────────────────────────────
    if (product.isExpired) {
      Get.snackbar(
        '❌ Expired Product',
        '${product.name} has expired and cannot be sold',
        backgroundColor: const Color(0xFF2A1A1A),
        colorText: const Color(0xFFFF4D6A),
        duration: const Duration(seconds: 2),
      );
      return;
    }

    final existing = cart.firstWhereOrNull((i) => i.product.id == product.id);
    final inCart = replace ? 0.0 : (existing?.quantity ?? 0);
    final available = product.stock - inCart;

    if (product.stock <= 0 || available < qty) {
      Get.snackbar(
        '⚠️ Not Enough Stock',
        '${product.name} — only ${product.stockLabel} ${product.unit} available',
        backgroundColor: const Color(0xFF2A1A1A),
        colorText: const Color(0xFFFF4D6A),
        duration: const Duration(seconds: 2),
      );
      return;
    }

    if (existing != null) {
      existing.quantity = replace ? qty : existing.quantity + qty;
      cart.refresh();
    } else {
      cart.add(CartItem(product: product, quantity: qty));
    }
  }

  void removeFromCart(String productId) =>
      cart.removeWhere((i) => i.product.id == productId);

  /// ← NEW: set an exact quantity (used by the weight modal + qty numpad)
  void setQty(String productId, double qty) {
    final item = cart.firstWhereOrNull((i) => i.product.id == productId);
    if (item == null) return;
    if (qty <= 0) {
      removeFromCart(productId);
      return;
    }
    if (qty > item.product.stock) {
      Get.snackbar(
        '⚠️ Max Stock',
        '${item.product.name} — only ${item.product.stockLabel} ${item.product.unit} available',
        backgroundColor: const Color(0xFF2A1A1A),
        colorText: const Color(0xFFFF4D6A),
        duration: const Duration(seconds: 2),
      );
      return;
    }
    item.quantity = qty;
    cart.refresh();
  }

  /// Step size: whole pieces for 'pcs', 0.25 for weighted items
  double _step(ProductModel p) => p.isWeighted ? 0.25 : 1;

  void incrementQty(String productId) {
    final item = cart.firstWhereOrNull((i) => i.product.id == productId);
    if (item == null) return;
    final next = item.quantity + _step(item.product);
    if (next > item.product.stock) {
      Get.snackbar(
        '⚠️ Max Stock',
        '${item.product.name} — only ${item.product.stockLabel} ${item.product.unit} available',
        backgroundColor: const Color(0xFF2A1A1A),
        colorText: const Color(0xFFFF4D6A),
        duration: const Duration(seconds: 2),
      );
      return;
    }
    item.quantity = next;
    cart.refresh();
  }

  void decrementQty(String productId) {
    final item = cart.firstWhereOrNull((i) => i.product.id == productId);
    if (item == null) return;
    final next = item.quantity - _step(item.product);
    if (next <= 0) {
      removeFromCart(productId);
    } else {
      item.quantity = next;
      cart.refresh();
    }
  }

  // ── ADDED: set custom price for one cart item ─────────────────────────────
  void setItemCustomPrice(String productId, double? price) {
    final item = cart.firstWhereOrNull((i) => i.product.id == productId);
    if (item != null) {
      item.customPrice = price;
      cart.refresh();
    }
  }

  void clearCart() {
    cart.clear();
    selectedCustomer.value = null;
    globalDiscount.value = 0;
    cashReceived.value = 0;
    kataAmount.value = 0;
    taxEnabled.value = false;
  }

  // ── Hold ──────────────────────────────────────────────────────────────────

  void holdOrder() {
    if (cart.isEmpty) return;
    heldOrders.add(List.from(cart));
    clearCart();
    Get.snackbar('Order Held', 'Sale #${heldOrders.length} saved',
        backgroundColor: const Color(0xFF1C2333),
        colorText: const Color(0xFFE8EAF0),
        duration: const Duration(seconds: 2));
  }

  void recallHeld(int index) {
    if (cart.isNotEmpty) holdOrder();
    cart.assignAll(heldOrders[index]);
    heldOrders.removeAt(index);
  }

  // ── Checkout entry ────────────────────────────────────────────────────────

  void startCashCheckout() {
    if (cart.isEmpty) return;
    checkoutType.value = CheckoutType.cash;
    cashReceived.value = 0;
    kataAmount.value = 0;
    showPaymentModal.value = true;
  }

  void startOnlineCheckout() {
    if (cart.isEmpty) return;
    checkoutType.value = CheckoutType.online;
    cashReceived.value = total;
    kataAmount.value = 0;
    showPaymentModal.value = true;
  }

  void startKataCheckout() {
    if (cart.isEmpty) return;
    if (selectedCustomer.value == null) {
      Get.snackbar(
        '⚠️ Select Customer',
        'Choose a customer before adding to Kata (credit)',
        backgroundColor: const Color(0xFF2A1E00),
        colorText: const Color(0xFFFFB020),
        duration: const Duration(seconds: 3),
        snackPosition: SnackPosition.TOP,
      );
      showCustomerModal.value = true;
      return;
    }

    // ── KATA LIMIT CHECK ──────────────────────────────────────────────
    // Use credit first — if customer has credit it reduces the new kata
    final cust = selectedCustomer.value!;
    final effectiveTotal = (cust.hasCredit)
        ? (total - cust.creditAmount).clamp(0, double.infinity)
        : total;

    if (!cust.hasCredit && effectiveTotal > 0) {
      try {
        final custCtrl = Get.find<CustomerController>();
        final error =
            custCtrl.checkKataLimit(cust.id, effectiveTotal.toDouble());
        if (error != null) {
          Get.snackbar(
            '🔒 Kata Limit Reached',
            error,
            backgroundColor: const Color(0xFF2A1A1A),
            colorText: const Color(0xFFFF8C42),
            duration: const Duration(seconds: 4),
            snackPosition: SnackPosition.TOP,
          );
          return;
        }
      } catch (_) {}
    }

    checkoutType.value = CheckoutType.kata;
    cashReceived.value = 0;
    kataAmount.value = total;
    showPaymentModal.value = true;
  }

  // ── Complete sale ─────────────────────────────────────────────────────────

  Future<void> completeSale() async {
    final type = checkoutType.value;
    if (type == CheckoutType.kata && selectedCustomer.value == null) {
      showPaymentModal.value = false;
      showCustomerModal.value = true;
      return;
    }
    try {
      final invoiceNo = await _db.nextInvoiceNumber();
      final saleId = newId();
      final now = DateTime.now();
      String method;
      switch (type) {
        case CheckoutType.cash:
          method = 'Cash';
          break;
        case CheckoutType.online:
          method = 'Online';
          break;
        case CheckoutType.kata:
          method = kataAmount.value >= total ? 'Kata' : 'Split';
          break;
      }

      final sale = SaleModel(
        id: saleId,
        invoiceNo: invoiceNo,
        customerId: selectedCustomer.value?.id,
        subtotal: subtotal,
        discountPct: globalDiscount.value,
        discountAmount: discountAmount,
        taxPct: taxEnabled.value ? taxRate.value : 0,
        taxAmount: taxAmount,
        total: total,
        cashReceived: cashReceived.value,
        change: change > 0 ? change : 0,
        paymentMethod: method,
        createdAt: now,
        userId: Get.isRegistered<AuthController>() ? AuthController.to.userId : '',
        userName:
            Get.isRegistered<AuthController>() ? AuthController.to.userName : '',
      );

      final items = cart
          .map((ci) => SaleItemModel(
                id: newId(),
                saleId: saleId,
                productId: ci.product.id,
                productName: ci.product.name,
                unitPrice:
                    ci.effectivePrice, // ← CHANGED: uses customPrice if set
                quantity: ci.quantity,
                discountPct: ci.discount,
                subtotal: ci.subtotal,
                costPrice: ci.product.costPrice, // ← real profit
              ))
          .toList();

      await _db.completeSale(
          sale: sale, items: items, customerId: selectedCustomer.value?.id);

      // ── FIXED: no more double kata entry ──────────────────────────────
      // SaleDao.completeSale already adds the kata balance + kata record
      // when paymentMethod == 'Kata'. Only a SPLIT sale needs recording
      // here, because SaleDao skips kata for any other method.
      if (method == 'Split' &&
          kataAmount.value > 0 &&
          selectedCustomer.value != null &&
          selectedCustomer.value!.id != _walkInId) {
        await _db.recordKataPayment(
          customerId: selectedCustomer.value!.id,
          amount: kataAmount.value,
          method: 'Kata',
          note: 'Sale $invoiceNo',
        );
      }

      for (final ci in cart) {
        final idx = allProducts.indexWhere((p) => p.id == ci.product.id);
        if (idx != -1) {
          allProducts[idx] = allProducts[idx].copyWith(
              // ← CHANGED: 0.0 / 99999.0 so clamp returns double not num
              stock:
                  (allProducts[idx].stock - ci.quantity).clamp(0.0, 99999.0));
        }
      }
      allProducts.refresh();

      lastInvoiceNo.value = invoiceNo;
      lastSale.value = sale;
      lastSaleItems.assignAll(items);
      showPaymentModal.value = false;

      if (type == CheckoutType.kata) {
        final name = selectedCustomer.value!.name;
        final amt = kataAmount.value > 0 ? kataAmount.value : total;
        Get.snackbar('📒 Kata Added',
            'Rs ${amt.toStringAsFixed(0)} added to $name\'s kata',
            backgroundColor: const Color(0xFF2A1E00),
            colorText: const Color(0xFFFFB020),
            duration: const Duration(seconds: 3));
      } else {
        showReceiptModal.value = true;
      }
      clearCart();
    } catch (e) {
      print(e.toString());
      Get.snackbar('❌ Error', e.toString(),
          backgroundColor: const Color(0xFF2A1A1A),
          colorText: const Color(0xFFFF4D6A));
    }
  }

  // ── Scanner ───────────────────────────────────────────────────────────────

  void onScanResult(String barcode) {
    barcodeBuffer.value = '';
    _addByBarcode(barcode);
  }

  Future<void> _addByBarcode(String barcode) async {
    ProductModel? found =
        allProducts.firstWhereOrNull((p) => p.barcode == barcode);
    found ??= await _db
        .searchProducts(barcode)
        .then((l) => l.firstWhereOrNull((p) => p.barcode == barcode));

    if (found != null) {
      // ← CHANGED: weighted item scanned → ask for the weight
      if (found.isWeighted) {
        openWeightModal(found);
        return;
      }
      addToCart(found);
      Get.snackbar('📦 Scanned', '${found.name} added to cart',
          backgroundColor: const Color(0xFF0D2E1F),
          colorText: const Color(0xFF00C896),
          duration: const Duration(seconds: 1));
    } else {
      Get.snackbar('❌ Not Found', 'No product for barcode: $barcode',
          backgroundColor: const Color(0xFF2A1A1A),
          colorText: const Color(0xFFFF4D6A),
          duration: const Duration(seconds: 2));
    }
  }

  // ── Numpad ────────────────────────────────────────────────────────────────

  void appendNumpad(String digit) {
    if (digit == '⌫') {
      if (numpadValue.value.isNotEmpty)
        numpadValue.value =
            numpadValue.value.substring(0, numpadValue.value.length - 1);
    } else if (digit == '.' && numpadValue.value.contains('.')) {
      return;
    } else {
      numpadValue.value += digit;
    }
    final val = double.tryParse(numpadValue.value) ?? 0;
    if (numpadTarget.value == 'cash') cashReceived.value = val;
    if (numpadTarget.value == 'discount')
      globalDiscount.value = val.clamp(0, 100);
    if (numpadTarget.value == 'kata') kataAmount.value = val.clamp(0, total);
    if (numpadTarget.value == 'tax') taxRate.value = val.clamp(0, 50);
    // ── ADDED: price override via numpad ──────────────────────────────────
    if (numpadTarget.value.startsWith('price_')) {
      final productId = numpadTarget.value.replaceFirst('price_', '');
      setItemCustomPrice(productId, val > 0 ? val : null);
    }
    // ── NEW: quantity override via numpad (supports decimals) ─────────────
    if (numpadTarget.value.startsWith('qty_')) {
      final productId = numpadTarget.value.replaceFirst('qty_', '');
      setQty(productId, val);
    }
  }

  void openNumpad(String target, double currentVal) {
    // Discount needs its own permission (a salesman may sell but not discount).
    if (target.contains('discount') &&
        Get.isRegistered<AuthController>() &&
        !AuthController.to.guard(Perm.posDiscount, action: 'give discounts')) {
      return;
    }
    numpadTarget.value = target;
    // ← CHANGED: qty targets keep decimals, money targets stay whole
    numpadValue.value = currentVal > 0
        ? (target.startsWith('qty_')
            ? fmtQty(currentVal)
            : currentVal.toStringAsFixed(0))
        : '';
    showNumpad.value = true;
  }

  void toggleTax() {
    taxEnabled.value = !taxEnabled.value;
    if (taxEnabled.value && taxRate.value == 0) taxRate.value = 17.0;
  }
}
