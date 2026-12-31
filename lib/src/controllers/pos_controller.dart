import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:posora/db/barcode_dao.dart';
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

// ─── One big card per article scanned in this sale ───────────────────────────

class ArticleCardData {
  final String key;

  /// The item scanned / added last (its size is outlined on the card).
  ProductModel scanned;

  /// Every colour + size of the article.
  List<ProductModel> variants;

  ArticleCardData(this.key, this.scanned, this.variants);
}

// ─── Panel filter chips ───────────────────────────────────────────────────────

/// One chip above the product panel. [key] is 'scan', 'all', 'sold' or
/// 'cat:<categoryId>'.
class PosFilter {
  final String key;
  final String label;
  const PosFilter(this.key, this.label);
}

// ─── Checkout type ────────────────────────────────────────────────────────────

enum CheckoutType { cash, online, kata }

// ─── Controller ───────────────────────────────────────────────────────────────

class PosController extends GetxController {
  final _db = DatabaseService.instance;
  StreamSubscription<String>? _stockSub;

  // ── Data ─────────────────────────────────────────────────────────────────
  final allCategories = <CategoryModel>[].obs;
  final customers = <CustomerModel>[].obs;
  final isLoading = false.obs;

  // ── Cart ─────────────────────────────────────────────────────────────────
  final cart = <CartItem>[].obs;
  final searchQuery = ''.obs;
  final selectedCustomer = Rxn<CustomerModel>();

  /// Bill discount. It is a percent, or a fixed Rs amount when
  /// [discountIsAmount] is true.
  final globalDiscount = 0.0.obs;
  final discountIsAmount = false.obs;
  final taxEnabled = false.obs;
  final taxRate = 17.0.obs;
  final heldOrders = <List<CartItem>>[].obs;
  final lastInvoiceNo = ''.obs;

  // ── Product panel ────────────────────────────────────────────────────────
  // The panel starts EMPTY and only ever holds one page of products, so the
  // POS opens instantly however many products the shop has. By default it
  // shows what the scanner has added; the chips load from the database only
  // when tapped.
  static const _pageSize = 60;

  /// 'scan' | 'all' | 'sold' | 'cat:<categoryId>'
  final panelFilter = 'scan'.obs;

  /// Products added by the scanner in this sale, newest first.
  final scanned = <ProductModel>[].obs;

  /// Result of the current database filter / search (not used in scan view).
  final panelProducts = <ProductModel>[].obs;
  final panelLoading = false.obs;
  final panelHasMore = false.obs;

  int _loadSeq = 0; // drops answers that arrive after a newer request
  bool _loadingMore = false;
  bool _weightFromScan = false;
  Timer? _searchTimer;
  Timer? _refreshTimer;
  Timer? _customerTimer;

  // ── Customers ─────────────────────────────────────────────────────────────
  final customerSearch = ''.obs;

  // ── Checkout state ────────────────────────────────────────────────────────
  final showPaymentModal = false.obs;
  final showCustomerModal = false.obs;

  /// Inside the customer popup: showing the "add customer" form.
  final addingCustomer = false.obs;
  final searchFocus = FocusNode(); // the product search box
  final newCustName = TextEditingController();
  final newCustPhone = TextEditingController();
  final newCustAddress = TextEditingController();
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

  // ── Keyboard sale flow ────────────────────────────────────────────────────
  // scan → price box (selected) → Enter → Cash button → Enter → amount →
  // Enter → sale done → Enter → receipt printed → new sale.

  /// The Cash button, so the price box can hand focus to it.
  final cashFocus = FocusNode(debugLabel: 'pos-cash');

  /// A neutral focus spot (no text box). Shortcuts H / D / R work while the
  /// cursor is here, and scanning works from here too.
  final posFocus = FocusNode(debugLabel: 'pos-neutral');

  /// The "held carts" list (R).
  final showHeldModal = false.obs;

  /// The "selling below cost" warning is on screen.
  final costWarnOpen = false.obs;

  bool get anyModalOpen =>
      costWarnOpen.value ||
      showPaymentModal.value ||
      showNumpad.value ||
      showReceiptModal.value ||
      showCustomerModal.value ||
      showWeightModal.value ||
      showHeldModal.value ||
      showReturnModal.value;

  // ── Return on the POS screen ──────────────────────────────────────────────

  /// On = the cart is a return: sold-out and expired items may be added and
  /// the sale buttons are off.
  final returnMode = false.obs;
  final showReturnModal = false.obs;
  final returnFocus = FocusNode(debugLabel: 'pos-return');

  /// Bills that contain everything in the cart, newest first.
  final returnBills = <ReturnBill>[].obs;
  final returnBill = Rxn<ReturnBill>(); // null = no bill
  final returnMethod = 'Cash'.obs;
  final returnLoading = false.obs;
  final returnSaving = false.obs;

  /// Shortcut H
  void shortcutHold() => holdOrder();

  /// Shortcut D
  void shortcutDiscount() {
    if (cart.isEmpty) return;
    openNumpad('discount', globalDiscount.value);
  }

  /// Shortcut R
  void openHeld() {
    if (heldOrders.isEmpty) {
      Get.snackbar('Held carts', 'No held carts',
          backgroundColor: const Color(0xFF1C2333),
          colorText: const Color(0xFFE8EAF0),
          duration: const Duration(seconds: 1));
      return;
    }
    showHeldModal.value = true;
  }

  /// The cart line whose price box must take focus (and select its text).
  String pendingPriceFocus = '';
  final priceFocusTick = 0.obs;

  /// Bumped on every scan: price boxes throw away what a leaked scanner
  /// character typed into them.
  final priceResetTick = 0.obs;

  /// The article shown in the details card (last scanned / added item) and
  /// every colour + size of it.
  /// Newest article on top. Scanning another size of an article already here
  /// moves its card to the top instead of adding a second one.
  final articleCards = <ArticleCardData>[].obs;

  static String articleKey(ProductModel p) {
    if (p.articleCode.isNotEmpty) return 'c:${p.articleCode}';
    final a = p.article.trim().toLowerCase();
    return a.isNotEmpty ? 'a:$a' : 'p:${p.id}';
  }

  bool _completing = false;

  /// Put the cursor in the price box of this cart line, text selected.
  void focusPrice(String productId) {
    pendingPriceFocus = productId;
    priceFocusTick.value++;
  }

  /// Move to the Cash button (after the price was entered).
  void focusCash() {
    if (cart.isEmpty) return;
    (returnMode.value ? returnFocus : cashFocus).requestFocus();
  }

  Future<void> _loadCardVariants(ArticleCardData d) async {
    try {
      final v = await BarcodeDao.instance.siblingsOf(d.scanned);
      if (!articleCards.contains(d)) return; // sale finished meanwhile
      d.variants = v.isEmpty ? [d.scanned] : v;
      articleCards.refresh();
    } catch (_) {}
  }

  /// How many of [p] are still on the shelf after what is in the cart.
  double remainingOf(ProductModel p) {
    final inCart = cart
        .where((c) => c.product.id == p.id)
        .fold<double>(0, (s, c) => s + c.quantity);
    final left = p.stock - inCart;
    return left < 0 ? 0 : left;
  }

  // ── Text controllers ──────────────────────────────────────────────────────
  final searchController = TextEditingController();
  final customerSearchController = TextEditingController();

  static const _walkInId = 'walk-in';

  @override
  void onInit() {
    super.onInit();
    loadData();
    _stockSub = _db.onDataChange.listen((table) {
      if (table == 'products' || table == 'sales') _scheduleRefresh();
      if (table == 'customers') _scheduleCustomerReload();
    });
    // closing the popup always leaves the add form
    ever(showCustomerModal, (open) {
      if (open != true) addingCustomer.value = false;
    });
    // Keep the keyboard flow going: after the receipt, back to scanning;
    // if the payment box is closed without a sale, back to the Cash button.
    ever(showReceiptModal, (open) {
      if (open != true) Future.microtask(() => posFocus.requestFocus());
    });
    ever(showReturnModal, (open) {
      if (open != true) Future.microtask(() => posFocus.requestFocus());
    });
    ever(showHeldModal, (open) {
      if (open != true) Future.microtask(() => posFocus.requestFocus());
    });
    ever(showPaymentModal, (open) {
      if (open == true) return;
      Future.microtask(() {
        if (showCustomerModal.value ||
            showNumpad.value ||
            showReceiptModal.value) {
          return;
        }
        (cart.isNotEmpty ? cashFocus : posFocus).requestFocus();
      });
    });
  }

  @override
  void onClose() {
    _stockSub?.cancel();
    _customerTimer?.cancel();
    searchFocus.dispose();
    cashFocus.dispose();
    returnFocus.dispose();
    posFocus.dispose();
    newCustName.dispose();
    newCustPhone.dispose();
    newCustAddress.dispose();
    _searchTimer?.cancel();
    _refreshTimer?.cancel();
    searchController.dispose();
    customerSearchController.dispose();
    super.onClose();
  }

  // ── Load data from DB ─────────────────────────────────────────────────────

  Future<void> loadData() async {
    isLoading.value = true;
    try {
      // Products are NOT loaded here — see the product panel above.
      final cats = await _db.getCategories();
      allCategories.assignAll(cats);
      await _loadCustomers();
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _loadCustomers() async {
    final custs = await _db.getCustomers(activeOnly: true);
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
    // keep the chosen customer's numbers (kata balance ...) up to date
    final sel = selectedCustomer.value;
    if (sel != null) {
      final fresh = customers.firstWhereOrNull((c) => c.id == sel.id);
      if (fresh != null) selectedCustomer.value = fresh;
    }
  }

  void _scheduleCustomerReload() {
    _customerTimer?.cancel();
    _customerTimer = Timer(const Duration(milliseconds: 150), () async {
      try {
        await _loadCustomers();
      } catch (_) {}
    });
  }

  /// Picks a customer from the popup (also continues a Kata checkout).
  void selectCustomer(CustomerModel c) {
    selectedCustomer.value = c;
    showCustomerModal.value = false;
    customerSearch.value = '';
    customerSearchController.clear();
    if (checkoutType.value == CheckoutType.kata) {
      kataAmount.value = total;
      showPaymentModal.value = true;
    }
  }

  /// Opens the add form inside the popup; what was typed in the search box
  /// is used as the name (or the phone, when it is only digits).
  void startAddCustomer() {
    final q = customerSearch.value.trim();
    final digits = RegExp(r'^[0-9+\- ]+$').hasMatch(q);
    newCustName.text = digits ? '' : q;
    newCustPhone.text = digits ? q : '';
    newCustAddress.clear();
    addingCustomer.value = true;
  }

  /// Saves the new customer, shows it in every customer list at once and
  /// selects it for this sale.
  Future<void> saveNewCustomer() async {
    final name = newCustName.text.trim();
    if (name.isEmpty) {
      Get.snackbar('Required', 'Customer name cannot be empty',
          backgroundColor: const Color(0xFF2A1A1A),
          colorText: const Color(0xFFFF4D6A),
          duration: const Duration(seconds: 2));
      return;
    }
    final now = DateTime.now();
    final c = CustomerModel(
        id: newId(),
        name: name,
        phone: newCustPhone.text.trim(),
        address: newCustAddress.text.trim(),
        joinedDate: now,
        createdAt: now,
        updatedAt: now);
    await _db.saveCustomer(c); // announces the change to every screen / PC
    if (!customers.any((x) => x.id == c.id)) customers.add(c);
    addingCustomer.value = false;
    selectCustomer(c);
    Get.snackbar('✅ Customer added', '"${c.name}" selected for this sale',
        backgroundColor: const Color(0xFF0D2E1F),
        colorText: const Color(0xFF00C896),
        duration: const Duration(seconds: 2));
  }

  /// Called by other screens after they changed products.
  Future<void> refreshProducts() => _refreshVisible();

  // ── Product panel logic ───────────────────────────────────────────────────

  /// The chips: Scanned, All, Sold Today, then one per category.
  List<PosFilter> get filters => [
        const PosFilter('scan', 'Scanned'),
        const PosFilter('all', 'All'),
        const PosFilter('sold', 'Sold Today'),
        ...allCategories.map((c) => PosFilter('cat:${c.id}', c.name)),
      ];

  /// Scanner view = the scanned cards; anything else comes from the database.
  bool get isScanView =>
      panelFilter.value == 'scan' && searchQuery.value.trim().isEmpty;

  /// What the panel draws right now.
  List<ProductModel> get shownProducts =>
      isScanView ? scanned.toList() : panelProducts.toList();

  void setFilter(String key) {
    panelFilter.value = key;
    searchController.clear();
    searchQuery.value = '';
    reloadPanel();
  }

  /// Typing in the search box: wait for a short pause, then ask the database.
  void onSearchChanged(String v) {
    searchQuery.value = v;
    _searchTimer?.cancel();
    _searchTimer = Timer(const Duration(milliseconds: 200), reloadPanel);
  }

  /// Enter in the search box: add the first match to the cart (price box
  /// then takes focus), like a scan.
  Future<void> addFirstSearchResult() async {
    final q = searchController.text.trim();
    if (q.isEmpty) return;
    _searchTimer?.cancel();
    searchQuery.value = q;
    await reloadPanel();
    if (panelProducts.isEmpty) {
      Get.snackbar('❌ Not Found', 'No product for "$q"',
          backgroundColor: const Color(0xFF2A1A1A),
          colorText: const Color(0xFFFF4D6A),
          duration: const Duration(seconds: 2));
      return;
    }
    final p = panelProducts.first;
    if (p.isWeighted) {
      openWeightModal(p);
      return;
    }
    if (addToCart(p)) {
      clearSearch();
      focusPrice(p.id);
    }
  }

  void clearSearch() {
    searchController.clear();
    searchQuery.value = '';
    _searchTimer?.cancel();
    reloadPanel();
  }

  Future<List<ProductModel>> _query(int offset, int limit) {
    final f = panelFilter.value;
    String? catId;
    DateTime? from, to;
    if (f.startsWith('cat:')) catId = f.substring(4);
    if (f == 'sold') {
      final now = DateTime.now();
      from = startOfDay(now);
      to = endOfDay(now);
    }
    return _db.getProductsPage(
        categoryId: catId,
        query: searchQuery.value,
        soldFrom: from,
        soldTo: to,
        limit: limit,
        offset: offset);
  }

  /// Loads the first page for the current chip / search. With [keepCount]
  /// it re-reads as many rows as are already on screen (used to refresh
  /// stock numbers without jumping back to the top).
  Future<void> reloadPanel({bool keepCount = false}) async {
    final seq = ++_loadSeq;
    if (isScanView) {
      panelLoading.value = false;
      panelHasMore.value = false;
      return;
    }
    final want = keepCount && panelProducts.length > _pageSize
        ? panelProducts.length
        : _pageSize;
    panelLoading.value = true;
    try {
      final rows = await _query(0, want);
      if (seq != _loadSeq) return;
      panelProducts.assignAll(rows);
      panelHasMore.value = rows.length >= want;
    } catch (e) {
      if (seq == _loadSeq) {
        panelProducts.clear();
        panelHasMore.value = false;
      }
    } finally {
      if (seq == _loadSeq) panelLoading.value = false;
    }
  }

  /// Next page, called when the grid is scrolled near its end.
  Future<void> loadMore() async {
    if (isScanView ||
        panelLoading.value ||
        _loadingMore ||
        !panelHasMore.value) {
      return;
    }
    _loadingMore = true;
    final seq = _loadSeq;
    try {
      final rows = await _query(panelProducts.length, _pageSize);
      if (seq != _loadSeq) return;
      panelProducts.addAll(rows);
      panelHasMore.value = rows.length >= _pageSize;
    } catch (_) {
      panelHasMore.value = false;
    } finally {
      _loadingMore = false;
    }
  }

  void _scheduleRefresh() {
    _refreshTimer?.cancel();
    _refreshTimer = Timer(const Duration(milliseconds: 300), _refreshVisible);
  }

  /// Fresh stock numbers for the cards on screen (nothing else is loaded).
  Future<void> _refreshVisible() async {
    try {
      if (scanned.isNotEmpty) {
        final fresh = await _db.getProductsByIds(scanned.map((p) => p.id).toList());
        final byId = {for (final p in fresh) p.id: p};
        for (var i = 0; i < scanned.length; i++) {
          final f = byId[scanned[i].id];
          if (f != null) scanned[i] = f;
        }
        scanned.refresh();
      }
      for (final d in articleCards.toList()) {
        final fresh = await _db.getProductsByIds([d.scanned.id]);
        if (fresh.isNotEmpty) d.scanned = fresh.first;
        await _loadCardVariants(d);
      }
      if (!isScanView) await reloadPanel(keepCount: true);
    } catch (_) {}
  }

  void _pushScanned(ProductModel p) {
    scanned.removeWhere((x) => x.id == p.id);
    scanned.insert(0, p);
    final key = articleKey(p);
    final i = articleCards.indexWhere((d) => d.key == key);
    if (i >= 0) {
      final d = articleCards.removeAt(i);
      d.scanned = p;
      articleCards.insert(0, d);
    } else {
      final d = ArticleCardData(key, p, [p]);
      articleCards.insert(0, d);
      _loadCardVariants(d);
    }
  }

  /// A scanned product appears (or moves to the top) in the panel.
  void _showScanned(ProductModel p) {
    _pushScanned(p);
    if (!isScanView) {
      panelFilter.value = 'scan';
      searchController.clear();
      searchQuery.value = '';
      _searchTimer?.cancel();
      reloadPanel();
    }
  }

  // ── Price code (cost price in code) ───────────────────────────────────────

  /// What the goods in the cart cost the shop.
  double get cartCost =>
      cart.fold(0.0, (s, i) => s + i.product.costPrice * i.quantity);

  /// Cart lines sold for less than they cost the shop (a lowered price and
  /// the bill discount both count). Empty while returning goods.
  List<CartItem> get belowCostLines {
    if (returnMode.value) return const [];
    final sub = subtotal;
    final keep = sub <= 0 ? 1.0 : 1 - discountAmount / sub;
    return cart
        .where((i) =>
            i.product.costPrice > 0 &&
            i.subtotal * keep + 0.5 < i.product.costPrice * i.quantity)
        .toList();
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
  /// Rs taken off the bill. Never more than the bill itself.
  double get discountAmount {
    final sub = subtotal;
    if (sub <= 0 || globalDiscount.value <= 0) return 0;
    final raw = discountIsAmount.value
        ? globalDiscount.value
        : sub * globalDiscount.value / 100;
    return raw.clamp(0.0, sub).toDouble();
  }

  /// The discount as a percent of the bill. This is what is saved with the
  /// sale, so returns and profit keep working for Rs discounts too.
  double get discountPctEffective {
    final sub = subtotal;
    return sub <= 0 ? 0 : discountAmount / sub * 100;
  }

  void setDiscountMode({required bool amount}) {
    if (discountIsAmount.value == amount) return;
    discountIsAmount.value = amount;
    globalDiscount.value = 0;
    numpadValue.value = '';
  }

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
    _weightFromScan = false;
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
    final added = addToCart(p, qty: qty, replace: true);
    if (added && _weightFromScan) _showScanned(p);
    closeWeightModal();
  }

  // ── Cart actions ──────────────────────────────────────────────────────────

  /// [qty] defaults to 1 for piece items. For weighted items the weight
  /// modal passes the exact amount. [replace] overwrites instead of adding.
  /// Returns true when the item went into the cart.
  bool addToCart(ProductModel product, {double qty = 1, bool replace = false}) {
    // ── ADDED: block expired products ─────────────────────────────────────
    if (product.isExpired && !returnMode.value) {
      Get.snackbar(
        '❌ Expired Product',
        '${product.name} has expired and cannot be sold',
        backgroundColor: const Color(0xFF2A1A1A),
        colorText: const Color(0xFFFF4D6A),
        duration: const Duration(seconds: 2),
      );
      return false;
    }

    final existing = cart.firstWhereOrNull((i) => i.product.id == product.id);
    final inCart = replace ? 0.0 : (existing?.quantity ?? 0);
    final available = product.stock - inCart;

    if (!returnMode.value && (product.stock <= 0 || available < qty)) {
      Get.snackbar(
        '⚠️ Not Enough Stock',
        '${product.name} — only ${product.stockLabel} ${product.unit} available'
            '${cart.isEmpty ? '. For a return, press Return first' : ''}',
        backgroundColor: const Color(0xFF2A1A1A),
        colorText: const Color(0xFFFF4D6A),
        duration: const Duration(seconds: 2),
      );
      return false;
    }

    if (existing != null) {
      existing.quantity = replace ? qty : existing.quantity + qty;
      cart.refresh();
    } else {
      cart.add(CartItem(product: product, quantity: qty));
    }
    // Everything in the cart is also a card in the Scanned view, whether it
    // came from the scanner or from a tap on All / a category.
    _pushScanned(product);
    return true;
  }

  void removeFromCart(String productId) {
    cart.removeWhere((i) => i.product.id == productId);
    // A scanned card leaves the panel together with its cart line.
    scanned.removeWhere((p) => p.id == productId);
    // ...and the article card goes when none of its sizes are left in the cart
    articleCards.removeWhere((d) =>
        !cart.any((c) => articleKey(c.product) == d.key));
  }

  /// ← NEW: set an exact quantity (used by the weight modal + qty numpad)
  void setQty(String productId, double qty) {
    final item = cart.firstWhereOrNull((i) => i.product.id == productId);
    if (item == null) return;
    if (qty <= 0) {
      removeFromCart(productId);
      return;
    }
    if (!returnMode.value && qty > item.product.stock) {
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
    if (!returnMode.value && next > item.product.stock) {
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
    returnMode.value = false;
    cart.clear();
    scanned.clear();
    articleCards.clear();
    pendingPriceFocus = '';
    selectedCustomer.value = null;
    globalDiscount.value = 0;
    cashReceived.value = 0;
    kataAmount.value = 0;
    taxEnabled.value = false;
  }

  // ── Hold ──────────────────────────────────────────────────────────────────

  void holdOrder() {
    if (cart.isEmpty || returnMode.value) return;
    heldOrders.add(List.from(cart));
    clearCart();
    Get.snackbar('Order Held', 'Sale #${heldOrders.length} saved',
        backgroundColor: const Color(0xFF1C2333),
        colorText: const Color(0xFFE8EAF0),
        duration: const Duration(seconds: 2));
  }

  void recallHeld(int index) {
    if (index < 0 || index >= heldOrders.length) return;
    if (returnMode.value) clearCart(); // a return is never held
    if (cart.isNotEmpty) holdOrder();
    if (index >= heldOrders.length) index = heldOrders.length - 1;
    cart.assignAll(heldOrders[index]);
    heldOrders.removeAt(index);
    // Show the recalled items as cards again (newest first).
    scanned.clear();
    articleCards.clear();
    for (final c in cart) {
      _pushScanned(c.product);
    }
  }

  // ── Checkout entry ────────────────────────────────────────────────────────

  void startCashCheckout() {
    if (cart.isEmpty || returnMode.value) return;
    checkoutType.value = CheckoutType.cash;
    cashReceived.value = total; // the amount box starts with the bill, selected
    kataAmount.value = 0;
    showPaymentModal.value = true;
  }

  void startOnlineCheckout() {
    if (cart.isEmpty || returnMode.value) return;
    checkoutType.value = CheckoutType.online;
    cashReceived.value = total;
    kataAmount.value = 0;
    showPaymentModal.value = true;
  }

  void startKataCheckout() {
    if (cart.isEmpty || returnMode.value) return;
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
    if (_completing || cart.isEmpty || returnMode.value) return; // double Enter must not sell twice
    final type = checkoutType.value;
    if (type == CheckoutType.kata && selectedCustomer.value == null) {
      showPaymentModal.value = false;
      showCustomerModal.value = true;
      return;
    }
    _completing = true;
    try {
      final invoiceNo0 = await _db.nextInvoiceNumber();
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

      final sale0 = SaleModel(
        id: saleId,
        invoiceNo: invoiceNo0,
        customerId: selectedCustomer.value?.id,
        subtotal: subtotal,
        discountPct: discountPctEffective,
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

      // With several PCs two sales can pick the same number; the database
      // then gives this one a fresh number and tells us which.
      final savedNo = await _db.completeSale(
          sale: sale0, items: items, customerId: selectedCustomer.value?.id);
      final sale = savedNo == sale0.invoiceNo ? sale0 : sale0.withInvoiceNo(savedNo);
      final invoiceNo = savedNo;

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

      _scheduleRefresh(); // cards on screen show the new stock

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
    } finally {
      _completing = false;
    }
  }

  // ── Return ────────────────────────────────────────────────────────────────

  bool _returnAllowed() =>
      !Get.isRegistered<AuthController>() ||
      AuthController.to.guard(Perm.salesReturn, action: 'process returns');

  /// Return button. Empty cart → return mode (then scan the items).
  /// Items in the cart → the confirm box.
  Future<void> startReturn() async {
    if (returnSaving.value || anyModalOpen) return;
    if (cart.isEmpty) {
      if (returnMode.value) {
        clearCart();
      } else if (_returnAllowed()) {
        returnMode.value = true;
      }
      return;
    }
    // Leaving the price box saves the price typed in it.
    posFocus.requestFocus();
    await Future<void>.delayed(const Duration(milliseconds: 60));
    if (cart.isEmpty || anyModalOpen || !_returnAllowed()) return;
    if (total <= 0) {
      Get.snackbar('⚠️ Enter Price', 'Enter the price to give back first',
          backgroundColor: const Color(0xFF2A1E00),
          colorText: const Color(0xFFFFB020),
          duration: const Duration(seconds: 2));
      return;
    }
    returnBills.clear();
    selectReturnBill(null);
    returnLoading.value = true;
    showReturnModal.value = true;
    try {
      final bills = await _findReturnBills();
      if (!showReturnModal.value) return;
      returnBills.assignAll(bills);
      if (bills.isNotEmpty) selectReturnBill(bills.first);
    } catch (e) {
      debugPrint('return bills: $e');
    } finally {
      returnLoading.value = false;
    }
  }

  Future<List<ReturnBill>> _findReturnBills() async {
    final want = {for (final c in cart) c.product.id: c.quantity};
    final sales = await _db.getSalesWithProduct(want.keys.first, limit: 40);
    final out = <ReturnBill>[];
    for (final sale in sales) {
      if (sale.total <= 0) continue; // a return itself
      final items = <String, List<SaleItemModel>>{};
      for (final i in await _db.getSaleItems(sale.id)) {
        items.putIfAbsent(i.productId, () => []).add(i);
      }
      if (!want.keys.every(items.containsKey)) continue;
      final done = await _db.getReturnedQty(sale.invoiceNo);
      final enough = want.entries.every((e) {
        final sold = items[e.key]!.fold<double>(0, (s, i) => s + i.quantity);
        return sold - (done[e.key] ?? 0) + 0.0001 >= e.value;
      });
      if (!enough) continue;
      out.add(ReturnBill(sale, items));
      if (out.length == 8) break;
    }
    final cust = selectedCustomer.value?.id;
    if (cust != null && cust != _walkInId) {
      final mine = out.where((b) => b.sale.customerId == cust).toList();
      return [...mine, ...out.where((b) => !mine.contains(b))];
    }
    return out;
  }

  void selectReturnBill(ReturnBill? b) {
    returnBill.value = b;
    final m = b?.sale.paymentMethod ?? 'Cash';
    returnMethod.value = (m == 'Kata' || m == 'Split')
        ? (returnCustomerId != null ? 'Kata' : 'Cash')
        : (m == 'Online' ? 'Online' : 'Cash');
  }

  /// Whose khata / total the return belongs to. Null = walk-in.
  String? get returnCustomerId {
    final b = returnBill.value;
    final id = b != null ? b.sale.customerId : selectedCustomer.value?.id;
    return id == _walkInId ? null : id;
  }

  String get returnCustomerName =>
      customers.firstWhereOrNull((c) => c.id == returnCustomerId)?.name ?? '';

  /// What was really paid on the chosen bill for the items in the cart.
  double? get returnPaid {
    final b = returnBill.value;
    if (b == null) return null;
    return cart.fold<double>(
        0, (s, c) => s + b.paidEach(c.product.id) * c.quantity);
  }

  Future<void> confirmReturn() async {
    if (returnSaving.value || returnLoading.value || cart.isEmpty) return;
    if (returnMethod.value == 'Kata' && returnCustomerId == null) return;
    returnSaving.value = true;
    try {
      final bill = returnBill.value;
      final id = newId();
      final amount = total;
      final auth =
          Get.isRegistered<AuthController>() ? AuthController.to : null;
      final sale = SaleModel(
        id: id,
        invoiceNo: '', // chosen by the database
        customerId: returnCustomerId,
        subtotal: -subtotal,
        discountPct: discountPctEffective,
        discountAmount: -discountAmount,
        taxPct: taxEnabled.value ? taxRate.value : 0,
        taxAmount: -taxAmount,
        total: -amount,
        cashReceived: 0,
        change: 0,
        paymentMethod: returnMethod.value,
        note: bill != null
            ? 'Return from ${bill.sale.invoiceNo}'
            : 'Return from POS (no bill)',
        createdAt: DateTime.now(),
        userId: auth?.userId ?? '',
        userName: auth?.userName ?? '',
      );
      final items = [
        for (final c in cart)
          SaleItemModel(
            id: newId(),
            saleId: id,
            productId: c.product.id,
            productName: c.product.name,
            unitPrice: c.effectivePrice,
            quantity: -c.quantity,
            discountPct: c.discount,
            subtotal: -c.subtotal,
            costPrice: bill?.costEach(c.product.id) ?? c.product.costPrice,
          )
      ];
      final no = await _db.completeReturn(
          sale: sale, items: items, billNo: bill?.sale.invoiceNo);
      showReturnModal.value = false;
      clearCart();
      _scheduleRefresh();
      Get.snackbar('↩ Return Done',
          '$no — Rs ${amount.toStringAsFixed(0)} back, stock added',
          backgroundColor: const Color(0xFF0D2E1F),
          colorText: const Color(0xFF00C896),
          duration: const Duration(seconds: 3));
    } catch (e) {
      debugPrint('return failed: $e');
      Get.snackbar(
          '❌ Return not saved',
          e is StateError
              ? '${e.message}. Nothing was changed'
              : 'Nothing was changed. Please try again',
          backgroundColor: const Color(0xFF2A1A1A),
          colorText: const Color(0xFFFF4D6A),
          duration: const Duration(seconds: 4));
    } finally {
      returnSaving.value = false;
    }
  }

  // ── Scanner ───────────────────────────────────────────────────────────────

  void onScanResult(String barcode) {
    barcodeBuffer.value = '';
    priceResetTick.value++; // drop any character the scan leaked into a price box
    if (searchController.text.isNotEmpty) clearSearch();
    _addByBarcode(barcode);
  }

  Future<void> _addByBarcode(String barcode) async {
    // One indexed lookup in the database — fast with any number of products.
    final found = await _db.findProductForScan(barcode);

    if (found != null) {
      // Weighted item scanned → ask for the weight first.
      if (found.isWeighted) {
        _weightFromScan = true;
        openWeightModal(found);
        return;
      }
      if (addToCart(found)) {
        _showScanned(found);
        focusPrice(found.id); // price box selected, ready to type
      }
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
    if (numpadTarget.value == 'discount') {
      final cap = discountIsAmount.value ? subtotal : 100.0;
      globalDiscount.value = val.clamp(0.0, cap).toDouble();
      // typed more than allowed → show the allowed number
      if (val > cap) numpadValue.value = fmtQty(cap);
    }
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
        ? (target.startsWith('qty_') || target == 'discount'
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

/// An earlier bill that a POS return can be taken from.
class ReturnBill {
  ReturnBill(this.sale, this.items);
  final SaleModel sale;
  final Map<String, List<SaleItemModel>> items;

  double _avg(String productId, double Function(SaleItemModel) value) {
    final lines = items[productId] ?? const <SaleItemModel>[];
    final qty = lines.fold<double>(0, (s, i) => s + i.quantity);
    if (qty <= 0) return 0;
    return lines.fold<double>(0, (s, i) => s + value(i)) / qty;
  }

  /// Paid for one piece, after the bill's discount and tax.
  double paidEach(String productId) => sale.subtotal <= 0
      ? 0
      : _avg(productId, (i) => i.subtotal) * sale.total / sale.subtotal;

  /// Cost of one piece when it was sold; null if the bill has none.
  double? costEach(String productId) {
    final c = _avg(productId, (i) => i.costPrice * i.quantity);
    return c > 0 ? c : null;
  }
}
