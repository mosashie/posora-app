import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:get/get.dart';
import 'package:posora/src/controllers/pos_controller.dart';
import 'package:posora/src/models/app_models.dart';
import 'package:posora/src/theme/ai_app_theme.dart';
import 'package:posora/src/utils/scanner_services.dart';
import 'package:posora/src/views/pos/pos_article_card.dart';
import 'package:posora/src/views/widget/touch_keyboard.dart';

import 'package:posora/src/views/pos/cost_text.dart';
import 'package:posora/src/services/shortcut_service.dart';
import 'package:posora/src/utils/recipe_services.dart' show ReceiptService;

// ═══════════════════════════════════════════════════════════════════════════════
//  PosScreen — wraps everything, handles keyboard/barcode events
// ═══════════════════════════════════════════════════════════════════════════════

class PosScreen extends StatefulWidget {
  const PosScreen({super.key});
  @override
  State<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends State<PosScreen> {
  Timer? _shortcutTimer;
  DateTime _lastKey = DateTime(2000);

  // ── Below-cost warning ────────────────────────────────────────────────────
  Worker? _costWatch;
  Timer? _costTimer;
  String _costShown = ''; // what the cashier already saw, so no repeat

  /// What is below cost right now (ids + price + qty), '' when nothing.
  String _costSig(PosController c) => c.belowCostLines
      .map((i) => '${i.product.id}:${i.effectivePrice}:${i.quantity}')
      .join('|');

  void _costSoon(PosController c) {
    _costTimer?.cancel();
    // Wait until typing stops, so a price typed digit by digit (numpad)
    // does not warn on the way.
    _costTimer = Timer(const Duration(milliseconds: 700), () => _costCheck(c));
  }

  void _costCheck(PosController c) {
    if (!mounted) return;
    final sig = _costSig(c);
    if (sig.isEmpty) {
      _costShown = ''; // back to normal: warn again next time
      return;
    }
    if (sig == _costShown) return;
    if (c.anyModalOpen) {
      _costSoon(c); // try again after the other window closes
      return;
    }
    _costShown = sig;
    _showBelowCost(c);
  }

  Future<void> _showBelowCost(PosController c) async {
    final lines = c.belowCostLines;
    if (lines.isEmpty) return;
    c.costWarnOpen.value = true;
    // true = keep the price, false = change it
    final keep = await Get.dialog<bool>(
      AlertDialog(
        backgroundColor: C.card,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: AppColors.red, width: 1.5)),
        title: Row(children: [
          const Icon(Icons.warning_amber_rounded,
              color: AppColors.red, size: 30),
          const SizedBox(width: 10),
          Expanded(
              child: Text('You are selling below the cost price',
                  style: TextStyle(
                      color: C.text,
                      fontSize: 17,
                      fontWeight: FontWeight.w800))),
        ]),
        content: SizedBox(
          width: 380,
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                    'This sale makes a loss on '
                    '${lines.length == 1 ? 'this item' : 'these items'}:',
                    style: TextStyle(color: C.textSub, fontSize: 13.5)),
                const SizedBox(height: 10),
                for (final i in lines.take(5))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(children: [
                      const Icon(Icons.circle,
                          size: 6, color: AppColors.red),
                      const SizedBox(width: 8),
                      Expanded(
                          child: Text(
                              [
                                i.product.name,
                                i.product.color.trim(),
                                i.product.size.trim()
                              ].where((e) => e.isNotEmpty).join(' / '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  color: C.text,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700))),
                    ]),
                  ),
                if (lines.length > 5)
                  Text('+ ${lines.length - 5} more',
                      style: TextStyle(color: C.textSub, fontSize: 12.5)),
              ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Get.back(result: false),
              child: const Text('Change price')),
          FilledButton(
              autofocus: true,
              style: FilledButton.styleFrom(backgroundColor: AppColors.red),
              onPressed: () => Get.back(result: true),
              child: const Text('OK, keep this price')),
        ],
      ),
      barrierDismissible: false,
    );
    c.costWarnOpen.value = false;
    if (!mounted) return;
    if (keep == false && lines.isNotEmpty) {
      _costShown = ''; // they are fixing it: warn again if still below
      c.focusPrice(lines.first.product.id);
    } else {
      c.focusCash();
    }
  }

  /// Shortcuts (keys chosen in Settings; default H hold · D discount ·
  /// R recall · / search).  They work while the cursor is NOT in a text box (or
  /// with Alt held, anywhere). A scanner types letters too, so the action
  /// waits a moment and is dropped if more keys follow.
  bool _onShortcutKey(KeyEvent e) {
    if (e is! KeyDownEvent) return false;
    final now = DateTime.now();
    final fast = now.difference(_lastKey).inMilliseconds < 120;
    _lastKey = now;
    _shortcutTimer?.cancel();
    if (fast || !mounted) return false;

    final hw = HardwareKeyboard.instance;
    if (hw.isControlPressed || hw.isMetaPressed) return false;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return false;

    final pos = Get.find<PosController>();
    if (pos.anyModalOpen) return false;

    final f = FocusManager.instance.primaryFocus;
    final inText =
        f?.context?.findAncestorWidgetOfExactType<EditableText>() != null;
    if (inText && !hw.isAltPressed) return false;

    final k = e.logicalKey;
    VoidCallback? action;
    final act = ShortcutService.instance.actionFor(k);
    if (act == PosAction.hold) {
      action = pos.shortcutHold;
    } else if (act == PosAction.discount) {
      action = pos.shortcutDiscount;
    } else if (act == PosAction.recall) {
      action = pos.openHeld;
    } else if (act == PosAction.search) {
      action = pos.searchFocus.requestFocus;
    }
    if (action == null) return false;
    final run = action;
    _shortcutTimer = Timer(const Duration(milliseconds: 160), () {
      if (mounted && !pos.anyModalOpen) run();
    });
    return true; // the letter itself is not typed anywhere
  }

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onShortcutKey);
    final pos = Get.find<PosController>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final c = FocusManager.instance.primaryFocus?.context;
      if (c == null ||
          c.findAncestorWidgetOfExactType<EditableText>() == null) {
        pos.posFocus.requestFocus();
      }
    });
    // Scanning works while the product search box (or nothing) has focus;
    // typing in other fields (customer name, phone ...) is never touched.
    ScannerService.to.setDefault(pos.onScanResult,
        passThroughTextFields: true, scanField: pos.searchFocus, owner: this);
    _costWatch = everAll([
      pos.cart,
      pos.globalDiscount,
      pos.discountIsAmount,
      pos.returnMode,
    ], (_) => _costSoon(pos));
  }

  @override
  void dispose() {
    _shortcutTimer?.cancel();
    _costTimer?.cancel();
    _costWatch?.dispose();
    HardwareKeyboard.instance.removeHandler(_onShortcutKey);
    ScannerService.to.clearDefault(owner: this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: Get.find<PosController>().posFocus,
      child: Column(children: [
        Expanded(
          child: Stack(
            children: [
              LayoutBuilder(builder: (_, c) {
                if (c.maxWidth < 800) return const _NarrowLayout();
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(flex: 3, child: _ProductPanel()),
                    SizedBox(width: 380, child: _CartPanel()),
                  ],
                );
              }),
              const _ModalLayer(),
            ],
          ),
        ),
        // Touch mode: on-screen keyboard (nothing when Touch mode is off)
        const TouchKeyboardBar(),
      ]),
    );
  }
}

// ─── Narrow layout ────────────────────────────────────────────────────────────

class _NarrowLayout extends StatefulWidget {
  const _NarrowLayout();
  @override
  State<_NarrowLayout> createState() => _NarrowLayoutState();
}

class _NarrowLayoutState extends State<_NarrowLayout> {
  bool _showCart = false;
  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<PosController>();
    return Stack(
      children: [
        _showCart ? _CartPanel() : _ProductPanel(),
        Positioned(
          bottom: 16,
          right: 16,
          child: Obx(() {
            // ── CHANGED: quantity is a double now, use line count instead
            final count = ctrl.totalItems;
            return FloatingActionButton.extended(
              onPressed: () => setState(() => _showCart = !_showCart),
              backgroundColor: AppColors.primary,
              label: Text(_showCart ? 'Products' : 'Cart ($count)'),
              icon: Icon(_showCart
                  ? Icons.grid_view_rounded
                  : Icons.shopping_cart_rounded),
            );
          }),
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  LEFT — Product Panel
// ═══════════════════════════════════════════════════════════════════════════════

class _ProductPanel extends StatelessWidget {
  _ProductPanel();

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<PosController>();

    return Container(
      color: C.bg,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          child: Row(children: [
            Expanded(
              child: Focus(
                onKeyEvent: (n, e) {
                  if (e is KeyDownEvent &&
                      e.logicalKey == LogicalKeyboardKey.escape) {
                    ctrl.posFocus.requestFocus();
                    return KeyEventResult.handled;
                  }
                  return KeyEventResult.ignored;
                },
                child: TextField(
                  controller: ctrl.searchController,
                  focusNode: ctrl.searchFocus,
                  onChanged: ctrl.onSearchChanged,
                  onEditingComplete: ctrl.addFirstSearchResult,
                  style: TextStyle(color: C.text, fontSize: 13),
                  decoration: InputDecoration(
                    hintText: 'Search or scan barcode...',
                    hintStyle: TextStyle(color: C.textMuted, fontSize: 13),
                    prefixIcon:
                        Icon(Icons.search_rounded, color: C.textSub, size: 18),
                    suffixIcon: Obx(() => ctrl.searchQuery.value.isNotEmpty
                        ? GestureDetector(
                            onTap: ctrl.clearSearch,
                            child: Icon(Icons.close_rounded,
                                color: C.textSub, size: 15))
                        : const SizedBox.shrink()),
                    filled: true,
                    fillColor: C.card,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: C.cardBorder)),
                    enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: C.cardBorder)),
                    focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(
                            color: AppColors.primary, width: 1.5)),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Obx(() => ctrl.barcodeBuffer.value.isNotEmpty
                ? Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppColors.green.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(8),
                      border:
                          Border.all(color: AppColors.green.withOpacity(0.4)),
                    ),
                    child: Row(children: [
                      Icon(Icons.qr_code_scanner_rounded,
                          color: AppColors.green, size: 16),
                      const SizedBox(width: 5),
                      Text('Scanning...',
                          style: TextStyle(
                              color: AppColors.green,
                              fontSize: 11,
                              fontWeight: FontWeight.w600)),
                    ]))
                : const SizedBox.shrink()),
          ]),
        ),
        const Expanded(child: _ProductGrid()),
      ]),
    );
  }
}

/// The cards. Draws only what is on screen and asks the controller for the
/// next page when the user scrolls near the end.
class _ProductGrid extends StatefulWidget {
  const _ProductGrid();
  @override
  State<_ProductGrid> createState() => _ProductGridState();
}

class _ProductGridState extends State<_ProductGrid> {
  final _sc = ScrollController();
  final ctrl = Get.find<PosController>();
  final _workers = <Worker>[];

  @override
  void initState() {
    super.initState();
    _sc.addListener(() {
      if (!_sc.hasClients) return;
      final pos = _sc.position;
      if (pos.hasPixels &&
          pos.hasContentDimensions &&
          pos.pixels > pos.maxScrollExtent - 600) {
        ctrl.loadMore();
      }
    });
    // New chip or new search → start again from the top. Only when the grid
    // has really been laid out (a fresh grid has no scroll position yet).
    void top(_) {
      try {
        if (_sc.hasClients && _sc.position.hasPixels) _sc.jumpTo(0);
      } catch (_) {}
    }

    _workers.add(ever(ctrl.searchQuery, top));
  }

  @override
  void dispose() {
    for (final w in _workers) {
      w.dispose();
    }
    _sc.dispose();
    super.dispose();
  }

  /// A big window may show more than one page: keep filling it.
  void _fillIfShort(bool more) {
    if (!mounted || !_sc.hasClients || !more) return;
    final pos = _sc.position;
    if (pos.hasContentDimensions && pos.maxScrollExtent <= 0) {
      ctrl.loadMore();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final products = ctrl.shownProducts;
      final scanView = ctrl.isScanView;
      final loading = ctrl.panelLoading.value;
      final more = ctrl.panelHasMore.value; // rebuild when it changes
      WidgetsBinding.instance.addPostFrameCallback((_) => _fillIfShort(more));

      // After a scan the panel shows the article card (sizes, colours, left).
      if (scanView) return const PosArticleCard();

      if (products.isEmpty) {
        if (!scanView && loading) {
          return const Center(
              child: CircularProgressIndicator(color: AppColors.primary));
        }
        return Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.search_off_rounded, size: 46, color: C.textMuted),
          const SizedBox(height: 12),
          Text('No products found',
              style: TextStyle(
                  color: C.textSub, fontSize: 14, fontWeight: FontWeight.w600)),
        ]));
      }

      return Stack(children: [
        GridView.builder(
          controller: _sc,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 180,
              mainAxisExtent: 128,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10),
          itemCount: products.length,
          itemBuilder: (_, i) =>
              _ProductCard(key: ValueKey(products[i].id), product: products[i]),
        ),
        if (loading)
          const Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: LinearProgressIndicator(
                  minHeight: 2, color: AppColors.primary)),
      ]);
    });
  }
}

// ─── Product card ─────────────────────────────────────────────────────────────

class _ProductCard extends StatefulWidget {
  final ProductModel product;
  const _ProductCard({super.key, required this.product});
  @override
  State<_ProductCard> createState() => _ProductCardState();
}

class _ProductCardState extends State<_ProductCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 100));
    _scale = Tween(begin: 1.0, end: 0.93)
        .animate(CurvedAnimation(parent: _anim, curve: Curves.easeOut));
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<PosController>();

    return GestureDetector(
      onTapDown: (_) => _anim.forward(),
      onTapUp: (_) {
        _anim.reverse();
        // ── CHANGED: weighted item → ask for kg / Rs instead of adding 1
        if (widget.product.isWeighted) {
          ctrl.openWeightModal(widget.product);
        } else {
          ctrl.addToCart(widget.product);
        }
      },
      onTapCancel: () => _anim.reverse(),
      child: ScaleTransition(
        scale: _scale,
        child: Obx(() {
          final inCart = ctrl.cart
              .firstWhereOrNull((i) => i.product.id == widget.product.id);
          final qty = inCart?.quantity ?? 0.0;
          final remaining = widget.product.stock - qty;

          // ── CHANGE 1: also block if expired ──────────────────────────────
          final isExpired = widget.product.isExpired;
          final isOut = !ctrl.returnMode.value &&
              (widget.product.stock <= 0 || remaining <= 0 || isExpired);

          return Container(
            decoration: BoxDecoration(
              color: qty > 0 ? AppColors.primary.withOpacity(0.1) : C.card,
              borderRadius: BorderRadius.circular(12),
              // ── CHANGE 2: red border for expired ─────────────────────────
              border: Border.all(
                color: isExpired
                    ? AppColors.red.withOpacity(0.5)
                    : qty > 0
                        ? AppColors.primary.withOpacity(0.5)
                        : C.cardBorder,
                width: (isExpired || qty > 0) ? 1.5 : 1,
              ),
            ),
            child: Stack(children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Text(widget.product.emoji,
                                style: const TextStyle(fontSize: 26)),
                            if (qty > 0) ...[
                              const SizedBox(width: 6),
                              Container(
                                constraints: const BoxConstraints(minWidth: 20),
                                height: 20,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 5),
                                decoration: BoxDecoration(
                                    color: AppColors.primary,
                                    borderRadius: BorderRadius.circular(10)),
                                child: Center(
                                    child: Text(fmtQty(qty),
                                        style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700))),
                              ),
                            ],
                            const SizedBox(width: 6),
                            // Cost: private code, or the real cost in quiet
                            // gray when the price code is off (no title).
                            Expanded(
                              child: Align(
                                alignment: Alignment.centerRight,
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: CostText(widget.product.costPrice,
                                      size: 15),
                                ),
                              ),
                            ),
                          ]),
                      const Spacer(),
                      Text(widget.product.name,
                          style: TextStyle(
                              color: isOut ? C.textMuted : C.text,
                              fontSize: 12,
                              fontWeight: FontWeight.w500),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 3),
                      Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            // ── CHANGED: show "/kg" for weighted items
                            Text(
                                'Rs ${widget.product.price.toStringAsFixed(0)}'
                                '${widget.product.isWeighted ? '/${widget.product.unit}' : ''}',
                                style: TextStyle(
                                    color: isOut ? C.textMuted : C.text,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700)),
                            // ── CHANGED: fmtQty so 19.5 doesn't print 19.500
                            Text(
                                qty > 0
                                    ? '${fmtQty(remaining)} left'
                                    : widget.product.stockLabel,
                                style: TextStyle(
                                    color: remaining < 5
                                        ? AppColors.orange
                                        : C.textMuted,
                                    fontSize: 10)),
                          ]),
                      // ── CHANGE 3: expiry badge ────────────────────────────────
                      if (widget.product.expiryDate != null)
                        Container(
                          margin: const EdgeInsets.only(top: 2),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 4, vertical: 1),
                          decoration: BoxDecoration(
                            color: widget.product.expiryColor.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(3),
                          ),
                          child: Text(
                            widget.product.expiryLabel,
                            style: TextStyle(
                                color: widget.product.expiryColor,
                                fontSize: 8,
                                fontWeight: FontWeight.w600),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ]),
              ),
              // ── CHANGE 4: Expired overlay ─────────────────────────────────
              if (isOut)
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                        color: Colors.black.withOpacity(isExpired ? 0.65 : 0.5),
                        borderRadius: BorderRadius.circular(12)),
                    child: Center(
                        child:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(
                        isExpired
                            ? '⛔'
                            : widget.product.stock <= 0
                                ? '📦'
                                : '🔒',
                        style: const TextStyle(fontSize: 20),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isExpired
                            ? 'Expired'
                            : widget.product.stock <= 0
                                ? 'Out of\nStock'
                                : 'Max\nReached',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: isExpired ? AppColors.red : Colors.white70,
                            fontSize: 11,
                            fontWeight: FontWeight.w700),
                      ),
                    ])),
                  ),
                ),
            ]),
          );
        }),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  RIGHT — Cart Panel
// ═══════════════════════════════════════════════════════════════════════════════

class _CartPanel extends StatelessWidget {
  _CartPanel();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: C.sidebar,
        border: Border(left: BorderSide(color: C.cardBorder)),
      ),
      child: Column(children: [
        const _ReturnBanner(),
        _CartHeader(),
        _CustomerSelector(),
        Divider(color: C.cardBorder, height: 1),
        const Expanded(child: _CartItems()),
        Divider(color: C.cardBorder, height: 1),
        _CartTotals(),
        _CheckoutButtons(),
      ]),
    );
  }
}

// ─── Cart header (unchanged) ──────────────────────────────────────────────────

class _CartHeader extends StatelessWidget {
  _CartHeader();
  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<PosController>();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 10),
      child: Row(children: [
        const Icon(Icons.shopping_cart_rounded,
            color: AppColors.primary, size: 18),
        const SizedBox(width: 8),
        Obx(() => Text('Cart  (${ctrl.totalItems})',
            style: TextStyle(
                color: C.text, fontSize: 15, fontWeight: FontWeight.w700))),
        const Spacer(),
        Obx(() => ctrl.heldOrders.isNotEmpty
            ? GestureDetector(
                onTap: ctrl.openHeld,
                child: Container(
                  margin: const EdgeInsets.only(right: 8),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.orange.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(6),
                    border:
                        Border.all(color: AppColors.orange.withOpacity(0.4)),
                  ),
                  child: Row(children: [
                    Icon(Icons.pause_rounded,
                        size: 12, color: AppColors.orange),
                    const SizedBox(width: 4),
                    Text('${ctrl.heldOrders.length} Held',
                        style: TextStyle(
                            color: AppColors.orange,
                            fontSize: 11,
                            fontWeight: FontWeight.w600)),
                  ]),
                ))
            : const SizedBox.shrink()),
        Obx(() => ctrl.cart.isEmpty
            ? const SizedBox.shrink()
            : GestureDetector(
                onTap: ctrl.clearCart,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                      color: AppColors.red.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(6)),
                  child: Text('Clear',
                      style: TextStyle(
                          color: AppColors.red,
                          fontSize: 11,
                          fontWeight: FontWeight.w600)),
                ))),
      ]),
    );
  }
}

// ─── Customer selector (unchanged) ───────────────────────────────────────────

class _CustomerSelector extends StatelessWidget {
  _CustomerSelector();
  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<PosController>();
    return Obx(() {
      final c = ctrl.selectedCustomer.value;
      return GestureDetector(
        onTap: () => ctrl.showCustomerModal.value = true,
        child: Container(
          margin: const EdgeInsets.fromLTRB(12, 4, 12, 10),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: c != null ? AppColors.primary.withOpacity(0.08) : C.card,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
                color: c != null
                    ? AppColors.primary.withOpacity(0.4)
                    : C.cardBorder),
          ),
          child: Row(children: [
            Icon(c != null ? Icons.person_rounded : Icons.person_add_rounded,
                size: 15, color: c != null ? AppColors.primary : C.textSub),
            const SizedBox(width: 8),
            Expanded(
                child: Text(c?.name ?? 'Select Customer',
                    style: TextStyle(
                        color: c != null ? C.text : C.textSub,
                        fontSize: 13,
                        fontWeight:
                            c != null ? FontWeight.w600 : FontWeight.w400))),
            if (c != null && c.kataBalance > 0)
              Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                      color: AppColors.orange.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(4)),
                  child: Text('Kata: Rs ${c.kataBalance.toStringAsFixed(0)}',
                      style: TextStyle(
                          color: AppColors.orange,
                          fontSize: 10,
                          fontWeight: FontWeight.w600))),
            if (c != null)
              GestureDetector(
                  onTap: () => ctrl.selectedCustomer.value = null,
                  child: Padding(
                      padding: EdgeInsets.only(left: 6),
                      child: Icon(Icons.close_rounded,
                          size: 14, color: C.textSub))),
            if (c == null)
              Icon(Icons.chevron_right_rounded, size: 16, color: C.textSub),
          ]),
        ),
      );
    });
  }
}

// ─── Cart items (unchanged) ───────────────────────────────────────────────────

// Table column widths of the cart (Item takes the rest).
const double _kPriceW = 76;
const double _kQtyW = 76;
const double _kAmtW = 52;

/// Extra width a table cell adds around its content (cell padding).
const double _kPad = 10;

/// One table cell: padding, content placed by [align], a line on its right
/// side (except the last column).
Widget _tCell(Widget child,
        {double? width,
        bool last = false,
        Alignment align = Alignment.center}) =>
    Container(
      width: width,
      alignment: align,
      padding: const EdgeInsets.symmetric(horizontal: _kPad / 2),
      decoration: BoxDecoration(
          border: last
              ? null
              : Border(right: BorderSide(color: C.cardBorder))),
      child: child,
    );

class _CartItems extends StatefulWidget {
  const _CartItems();
  @override
  State<_CartItems> createState() => _CartItemsState();
}

class _CartItemsState extends State<_CartItems> {
  final ctrl = Get.find<PosController>();
  final _sc = ScrollController();
  Worker? _w;

  @override
  void initState() {
    super.initState();
    // A newly scanned line is at the bottom: scroll there so its price box
    // exists (and can take the cursor).
    _w = ever(ctrl.priceFocusTick, (_) {
      void down() {
        if (_sc.hasClients) _sc.jumpTo(_sc.position.maxScrollExtent);
      }

      WidgetsBinding.instance.addPostFrameCallback((_) {
        down();
        WidgetsBinding.instance.addPostFrameCallback((_) => down());
      });
    });
  }

  @override
  void dispose() {
    _w?.dispose();
    _sc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (ctrl.cart.isEmpty) {
        return Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(ctrl.returnMode.value ? '↩' : '🛒',
              style: TextStyle(
                  color: ctrl.returnMode.value ? AppColors.red : null,
                  fontSize: 36)),
          const SizedBox(height: 10),
          Text(ctrl.returnMode.value ? 'Return' : 'Cart is empty',
              style: TextStyle(color: C.textSub, fontSize: 13)),
          const SizedBox(height: 4),
          Text(
              ctrl.returnMode.value
                  ? 'Scan the product the customer brought back'
                  : 'Scan a product to start a sale',
              style: TextStyle(color: C.textMuted, fontSize: 11)),
        ]));
      }
      Widget h(String t, {TextAlign align = TextAlign.center}) => Text(t,
          textAlign: align,
          style: TextStyle(
              color: C.textMuted, fontSize: 10.5, fontWeight: FontWeight.w700));
      // A real table: outer border, shaded header, a line between every
      // column and between every row.
      return Container(
        margin: const EdgeInsets.fromLTRB(6, 6, 6, 6),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
            border: Border.all(color: C.cardBorder),
            borderRadius: BorderRadius.circular(10)),
        child: Column(children: [
          Container(
            height: 30,
            color: C.bg,
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(
                  child: _tCell(h('Item', align: TextAlign.left),
                      align: Alignment.centerLeft)),
              _tCell(h('Price'), width: _kPriceW + _kPad),
              _tCell(h('Qty'), width: _kQtyW + _kPad),
              _tCell(h('Amount'), width: _kAmtW + _kPad, last: true),
            ]),
          ),
          Divider(color: C.cardBorder, height: 1),
          Expanded(
            child: ListView.separated(
              controller: _sc,
              padding: EdgeInsets.zero,
              itemCount: ctrl.cart.length,
              separatorBuilder: (_, __) =>
                  Divider(color: C.cardBorder, height: 1),
              itemBuilder: (_, i) => _CartRow(
                  key: ValueKey(ctrl.cart[i].product.id), item: ctrl.cart[i]),
            ),
          ),
        ]),
      );
    });
  }
}

// ─── Cart row — price box is editable right away ──────────────────────────────
//
// After a scan the price box of the new line gets the cursor with all the text
// selected: type the new price and press Enter → the Cash button gets focus.
// Without typing, Enter keeps the shelf price. A different price is used for
// this sale only; the product's own price never changes.

class _CartRow extends StatefulWidget {
  final CartItem item;
  const _CartRow({super.key, required this.item});

  @override
  State<_CartRow> createState() => _CartRowState();
}

class _CartRowState extends State<_CartRow> {
  final ctrl = Get.find<PosController>();
  final _tc = TextEditingController();
  final _fn = FocusNode();
  final _workers = <Worker>[];

  CartItem get item => widget.item;

  static String _fmt(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  @override
  void initState() {
    super.initState();
    _tc.text = _fmt(item.effectivePrice);
    _fn.addListener(_onFocusChange);
    // a scan must still work while this box has the cursor
    ScannerService.to.allowScanIn(_fn);
    _workers.add(ever(ctrl.priceFocusTick, (_) => _takeFocus()));
    _workers.add(ever(ctrl.priceResetTick, (_) => _resetText()));
    WidgetsBinding.instance.addPostFrameCallback((_) => _takeFocus());
  }

  @override
  void didUpdateWidget(covariant _CartRow old) {
    super.didUpdateWidget(old);
    // price changed from elsewhere (reset button, numpad) → show it
    if (!_fn.hasFocus) _resetText();
  }

  @override
  void dispose() {
    for (final w in _workers) {
      w.dispose();
    }
    ScannerService.to.disallowScanIn(_fn);
    _fn.removeListener(_onFocusChange);
    _fn.dispose();
    _tc.dispose();
    super.dispose();
  }

  void _resetText() {
    if (!mounted) return;
    final t = _fmt(item.effectivePrice);
    if (_tc.text != t) {
      _tc.text = t;
      _tc.selection = TextSelection.collapsed(offset: t.length);
    }
  }

  void _selectAll() {
    if (!mounted || !_fn.hasFocus) return;
    _tc.selection = TextSelection(baseOffset: 0, extentOffset: _tc.text.length);
  }

  void _onFocusChange() {
    if (_fn.hasFocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _selectAll());
      final ctx = context;
      if (ctx.mounted) {
        Scrollable.ensureVisible(ctx,
            duration: const Duration(milliseconds: 120), alignment: 0.5);
      }
    } else {
      _commit();
    }
  }

  void _takeFocus() {
    if (!mounted) return;
    if (ctrl.pendingPriceFocus != item.product.id) return;
    ctrl.pendingPriceFocus = '';
    _resetText();
    _fn.requestFocus();
    WidgetsBinding.instance.addPostFrameCallback((_) => _selectAll());
  }

  /// Save what is in the box as this sale's price for the line.
  void _commit() {
    final v = double.tryParse(_tc.text.trim());
    if (v == null || v <= 0) {
      _resetText();
      return;
    }
    final shelf = item.product.price;
    final custom = (v - shelf).abs() < 0.005 ? null : v;
    final cur = item.customPrice;
    if ((custom == null && cur != null) ||
        (custom != null && (cur == null || (cur - custom).abs() > 0.0001))) {
      ctrl.setItemCustomPrice(item.product.id, custom);
    }
    _resetText();
  }

  void _enter() {
    _commit();
    ctrl.focusCash();
  }

  @override
  Widget build(BuildContext context) {
    final hasCustom = item.customPrice != null;
    final variant = [item.product.color.trim(), item.product.size.trim()]
        .where((e) => e.isNotEmpty)
        .join(' / ');

    return SizedBox(
      height: 58,
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // ── Item ──────────────────────────────────────────────────────
        Expanded(
          child: _tCell(align: Alignment.centerLeft, Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
            Text(item.product.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: C.text, fontSize: 12.5, fontWeight: FontWeight.w700)),
            if (variant.isNotEmpty)
              Text(variant,
                  style: TextStyle(color: C.textSub, fontSize: 11),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
          ])),
        ),
        // ── Price (type a new price here, Enter = keep) ───────────────
        _tCell(
          width: _kPriceW + _kPad,
          SizedBox(
          width: _kPriceW,
          height: 36,
          child: Focus(
            onKeyEvent: (node, e) {
              if (e is KeyDownEvent &&
                  e.logicalKey == LogicalKeyboardKey.escape) {
                _resetText();
                ctrl.posFocus.requestFocus();
                return KeyEventResult.handled;
              }
              return KeyEventResult.ignored;
            },
            child: TextField(
              controller: _tc,
              focusNode: _fn,
              textAlign: TextAlign.center,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[\d.]'))
              ],
              onEditingComplete: _enter,
              style: TextStyle(
                  color: hasCustom ? AppColors.orange : C.text,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800),
              decoration: InputDecoration(
                isDense: true,
                filled: true,
                fillColor: C.bg,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
                suffixIcon: hasCustom
                    ? GestureDetector(
                        onTap: () =>
                            ctrl.setItemCustomPrice(item.product.id, null),
                        child: Tooltip(
                            message:
                                'Back to Rs ${item.product.price.toStringAsFixed(0)}',
                            child: Icon(Icons.restart_alt_rounded,
                                size: 16, color: AppColors.orange)),
                      )
                    : null,
                suffixIconConstraints:
                    const BoxConstraints(minWidth: 22, minHeight: 22),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: C.cardBorder)),
                enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(
                        color: hasCustom
                            ? AppColors.orange.withOpacity(0.6)
                            : C.cardBorder)),
                focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide:
                        const BorderSide(color: AppColors.primary, width: 2)),
              ),
            ),
          ),
        )),
        // ── Qty ───────────────────────────────────────────────────────
        _tCell(
          width: _kQtyW + _kPad,
          Row(mainAxisSize: MainAxisSize.min, children: [
            _qBtn(Icons.remove_rounded, () => ctrl.decrementQty(item.product.id)),
            GestureDetector(
              onTap: () =>
                  ctrl.openNumpad('qty_${item.product.id}', item.quantity),
              child: SizedBox(
                  width: 30,
                  child: Text(item.qtyLabel,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: C.text,
                          fontSize: 14,
                          fontWeight: FontWeight.w800))),
            ),
            _qBtn(Icons.add_rounded, () => ctrl.incrementQty(item.product.id)),
          ]),
        ),
        // ── Amount ────────────────────────────────────────────────────
        _tCell(
          width: _kAmtW + _kPad,
          last: true,
          align: Alignment.centerRight,
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(item.subtotal.toStringAsFixed(0),
                style: TextStyle(
                    color: C.text, fontSize: 13.5, fontWeight: FontWeight.w800)),
          ),
        ),
      ]),
    );
  }

  Widget _qBtn(IconData icon, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
                color: C.card,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: C.cardBorder)),
            child: Icon(icon, size: 14, color: C.textSub)),
      );
}

// ─── Cart totals (unchanged) ──────────────────────────────────────────────────

class _CartTotals extends StatelessWidget {
  _CartTotals();
  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<PosController>();
    return Obx(() {
      // Read inside the Obx so these follow the cart and the Settings key.
      final isAmt = ctrl.discountIsAmount.value;
      final dv = ctrl.globalDiscount.value;
      final discLabel = isAmt ? 'Rs ${fmtQty(dv)}' : '${fmtQty(dv)}%';
      return Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
        child: Column(children: [
          _row('Subtotal', 'Rs ${ctrl.subtotal.toStringAsFixed(0)}', C.text),
          if (ctrl.discountAmount > 0)
            _row(
                isAmt ? 'Discount' : 'Discount ($discLabel)',
                '- Rs ${ctrl.discountAmount.toStringAsFixed(0)}',
                C.text),
          if (ctrl.taxEnabled.value)
            _row('GST (${ctrl.taxRate.value.toStringAsFixed(0)}%)',
                '+ Rs ${ctrl.taxAmount.toStringAsFixed(0)}', C.text),
          Divider(color: C.cardBorder, height: 14),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('TOTAL',
                style: TextStyle(
                    color: C.text, fontSize: 14, fontWeight: FontWeight.w700)),
            // Total cost of the cart (private code, or the real cost in quiet
            // gray when the price code is off). No title.
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: CostText(ctrl.cartCost, size: 15),
                  ),
                ),
              ),
            ),
            Text('Rs ${ctrl.total.toStringAsFixed(0)}',
                style: TextStyle(
                    color: C.text,
                    fontSize: 20,
                    fontWeight: FontWeight.w800)),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
                child: GestureDetector(
              onTap: () => ctrl.openNumpad('discount', dv),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 7),
                decoration: BoxDecoration(
                    color: C.card,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: C.cardBorder)),
                child:
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(Icons.local_offer_rounded, size: 13, color: C.textSub),
                  const SizedBox(width: 5),
                  Text(dv > 0 ? 'Disc $discLabel' : 'Discount',
                      style: TextStyle(color: C.textSub, fontSize: 11)),
                ]),
              ),
            )),
            const SizedBox(width: 6),
            GestureDetector(
              onTap: ctrl.toggleTax,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: ctrl.taxEnabled.value
                      ? AppColors.primary.withOpacity(0.15)
                      : C.card,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                      color: ctrl.taxEnabled.value
                          ? AppColors.primary
                          : C.cardBorder,
                      width: ctrl.taxEnabled.value ? 1.5 : 1),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.receipt_long_rounded,
                      size: 13,
                      color: ctrl.taxEnabled.value
                          ? AppColors.primary
                          : C.textSub),
                  const SizedBox(width: 4),
                  Text(
                      ctrl.taxEnabled.value
                          ? 'GST ${ctrl.taxRate.value.toStringAsFixed(0)}%'
                          : 'GST',
                      style: TextStyle(
                          color: ctrl.taxEnabled.value
                              ? AppColors.primary
                              : C.textSub,
                          fontSize: 11,
                          fontWeight: ctrl.taxEnabled.value
                              ? FontWeight.w600
                              : FontWeight.w400)),
                ]),
              ),
            ),
          ]),
        ]),
      );
    });
  }

  Widget _row(String l, String v, Color vc) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child:
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(l, style: TextStyle(color: C.textSub, fontSize: 12)),
          Text(v,
              style: TextStyle(
                  color: vc, fontSize: 12, fontWeight: FontWeight.w500)),
        ]),
      );
}

// ═══════════════════════════════════════════════════════════════════════════════
//  CHECKOUT BUTTONS (unchanged)
// ═══════════════════════════════════════════════════════════════════════════════

class _CheckoutButtons extends StatelessWidget {
  _CheckoutButtons();

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<PosController>();
    return Obx(() {
      final canSell = ctrl.cart.isNotEmpty && !ctrl.returnMode.value;
      return Container(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 14),
        child: Column(children: [
          Row(children: [
            GestureDetector(
              onTap: ctrl.holdOrder,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                decoration: BoxDecoration(
                    color: C.card,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: C.cardBorder)),
                child: Icon(Icons.pause_circle_outline_rounded,
                    color: AppColors.orange, size: 20),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
                child: Row(children: [
              Expanded(
                  child: _CheckoutBtn(
                      focusNode: ctrl.cashFocus,
                      label: 'Cash',
                      icon: '💵',
                      color: AppColors.green,
                      enabled: canSell,
                      onTap: ctrl.startCashCheckout)),
              const SizedBox(width: 6),
              Expanded(
                  child: _CheckoutBtn(
                      label: 'Online',
                      icon: '📱',
                      color: AppColors.primary,
                      enabled: canSell,
                      onTap: ctrl.startOnlineCheckout)),
              const SizedBox(width: 6),
              Expanded(
                  child: _CheckoutBtn(
                      label: 'Kata',
                      icon: '📒',
                      color: AppColors.orange,
                      enabled: canSell,
                      onTap: ctrl.startKataCheckout)),
              const SizedBox(width: 6),
              Expanded(
                  child: _CheckoutBtn(
                      focusNode: ctrl.returnFocus,
                      label: 'Return',
                      icon: '↩️',
                      color: AppColors.red,
                      enabled: true,
                      onTap: ctrl.startReturn)),
            ])),
          ]),
          const SizedBox(height: 6),
          Obx(() {
            final s = ShortcutService.instance;
            return Text(
                '${s.labelOf(PosAction.hold)} hold  ·  '
                '${s.labelOf(PosAction.discount)} discount  ·  '
                '${s.labelOf(PosAction.recall)} recall  ·  '
                '${s.labelOf(PosAction.search)} search',
                style: TextStyle(color: C.textMuted, fontSize: 10));
          }),
        ]),
      );
    });
  }
}

class _CheckoutBtn extends StatefulWidget {
  final String label;
  final String icon;
  final Color color;
  final bool enabled;
  final VoidCallback onTap;
  final FocusNode? focusNode;
  const _CheckoutBtn(
      {this.focusNode,
      required this.label,
      required this.icon,
      required this.color,
      required this.enabled,
      required this.onTap});

  @override
  State<_CheckoutBtn> createState() => _CheckoutBtnState();
}

class _CheckoutBtnState extends State<_CheckoutBtn> {
  FocusNode? _own;
  FocusNode get _node => widget.focusNode ?? (_own ??= FocusNode());
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _node.addListener(_onFocus);
  }

  @override
  void dispose() {
    _node.removeListener(_onFocus);
    _own?.dispose();
    super.dispose();
  }

  void _onFocus() {
    if (mounted && _focused != _node.hasFocus) {
      setState(() => _focused = _node.hasFocus);
    }
  }

  KeyEventResult _key(FocusNode n, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.enter ||
        k == LogicalKeyboardKey.numpadEnter ||
        k == LogicalKeyboardKey.space) {
      if (widget.enabled) widget.onTap();
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.arrowRight) {
      n.focusInDirection(TraversalDirection.right);
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.arrowLeft) {
      n.focusInDirection(TraversalDirection.left);
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.escape) {
      Get.find<PosController>().posFocus.requestFocus();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color;
    final enabled = widget.enabled;
    return Focus(
      focusNode: _node,
      onKeyEvent: _key,
      child: GestureDetector(
        onTap: enabled ? widget.onTap : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: enabled ? color.withOpacity(_focused ? 0.3 : 0.15) : C.card,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
                color: _focused
                    ? color
                    : (enabled ? color.withOpacity(0.5) : C.cardBorder),
                width: _focused ? 3 : (enabled ? 1.5 : 1)),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(widget.icon, style: const TextStyle(fontSize: 18)),
            const SizedBox(height: 3),
            Text(widget.label,
                style: TextStyle(
                    color: enabled ? color : C.textMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w700)),
          ]),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  MODAL LAYER — CHANGED: weight modal added
// ═══════════════════════════════════════════════════════════════════════════════

class _ModalLayer extends StatelessWidget {
  const _ModalLayer();
  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<PosController>();
    return Obx(() {
      final pay = ctrl.showPaymentModal.value;
      final numpad = ctrl.showNumpad.value;
      final customer = ctrl.showCustomerModal.value;
      final receipt = ctrl.showReceiptModal.value;
      final weight = ctrl.showWeightModal.value; // ← NEW
      final held = ctrl.showHeldModal.value;
      final ret = ctrl.showReturnModal.value;
      if (!pay &&
          !numpad &&
          !customer &&
          !receipt &&
          !weight &&
          !held &&
          !ret)
        return const SizedBox.shrink();
      Widget modal;
      if (ret)
        modal = const _ReturnModal();
      else if (held)
        modal = _HeldModal();
      else if (weight)
        modal = _WeightModal(); // ← NEW (checked first)
      else if (numpad)
        modal = _NumpadModal();
      else if (pay)
        modal = _PaymentModal();
      else if (receipt)
        modal = _ReceiptModal();
      else
        modal = _CustomerModal();
      return GestureDetector(
        onTap: () {
          if (ret) {
            if (!ctrl.returnSaving.value) ctrl.showReturnModal.value = false;
          } else if (!receipt) {
            ctrl.showPaymentModal.value = false;
            ctrl.showNumpad.value = false;
            ctrl.showCustomerModal.value = false;
            ctrl.showHeldModal.value = false;
            ctrl.closeWeightModal(); // ← NEW
          }
        },
        child: Container(
          color: Colors.black.withOpacity(0.6),
          child: Center(child: GestureDetector(onTap: () {}, child: modal)),
        ),
      );
    });
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  Return — banner over the cart and the confirm box
// ═══════════════════════════════════════════════════════════════════════════════

class _ReturnBanner extends StatelessWidget {
  const _ReturnBanner();

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<PosController>();
    return Obx(() {
      if (!ctrl.returnMode.value) return const SizedBox.shrink();
      return Container(
        width: double.infinity,
        color: AppColors.red,
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        child: Row(children: [
          const Icon(Icons.keyboard_return_rounded,
              color: Colors.white, size: 18),
          const SizedBox(width: 8),
          const Expanded(
            child: Text('RETURN',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w800)),
          ),
          TextButton(
            onPressed: () {
              ctrl.clearCart();
              ctrl.posFocus.requestFocus();
            },
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            child: const Text('Cancel'),
          ),
        ]),
      );
    });
  }
}

class _ReturnModal extends StatefulWidget {
  const _ReturnModal();

  @override
  State<_ReturnModal> createState() => _ReturnModalState();
}

class _ReturnModalState extends State<_ReturnModal> {
  final ctrl = Get.find<PosController>();
  DateTime _lastKey = DateTime(2000);

  void _close() {
    if (!ctrl.returnSaving.value) ctrl.showReturnModal.value = false;
  }

  bool _onKey(KeyEvent e) {
    final now = DateTime.now();
    final gap = now.difference(_lastKey).inMilliseconds;
    _lastKey = now;
    if (_isEnter(e)) {
      // A scanner types fast and ends with Enter: that must not confirm.
      if (gap > 100) ctrl.confirmReturn();
      return true;
    }
    if (e.logicalKey == LogicalKeyboardKey.escape) {
      _close();
      return true;
    }
    return false;
  }

  String _date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  @override
  Widget build(BuildContext context) {
    return _KeyModal(
      onKey: _onKey,
      child: Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          width: 420,
          decoration: BoxDecoration(
              color: C.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: C.cardBorder)),
          child: Obx(() {
            final loading = ctrl.returnLoading.value;
            final saving = ctrl.returnSaving.value;
            final bills = ctrl.returnBills.toList();
            final bill = ctrl.returnBill.value;
            final method = ctrl.returnMethod.value;
            final total = ctrl.total;
            final paid = ctrl.returnPaid;
            final can = !loading && !saving;
            return Column(mainAxisSize: MainAxisSize.min, children: [
              _modalHeader(icon: '↩️', title: 'Return', onClose: _close),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(children: [
                    for (final i in ctrl.cart)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(children: [
                          Expanded(
                            child: Text(
                                '${i.product.name}  × ${i.qtyWithUnit}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: C.text, fontSize: 13)),
                          ),
                          const SizedBox(width: 8),
                          Text('Rs ${i.subtotal.toStringAsFixed(0)}',
                              style: TextStyle(
                                  color: C.text,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600)),
                        ]),
                      ),
                    const SizedBox(height: 14),
                    _sectionLabel('Which bill?'),
                    const SizedBox(height: 6),
                    if (loading)
                      const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2)),
                      )
                    else
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 170),
                        child: ListView(shrinkWrap: true, children: [
                          for (final b in bills) _billTile(b, bill == b),
                          _billTile(null, bill == null),
                        ]),
                      ),
                    const SizedBox(height: 12),
                    _sectionLabel('Give money back by'),
                    const SizedBox(height: 6),
                    Row(children: [
                      _methodChip('Cash', AppColors.green, method),
                      const SizedBox(width: 6),
                      _methodChip('Online', AppColors.primary, method),
                      if (ctrl.returnCustomerId != null) ...[
                        const SizedBox(width: 6),
                        _methodChip('Kata', AppColors.orange, method),
                      ],
                    ]),
                    if (method == 'Kata')
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                            'Taken off the kata of ${ctrl.returnCustomerName}. No cash given.',
                            style: TextStyle(color: C.textSub, fontSize: 12)),
                      ),
                    const SizedBox(height: 14),
                    if (paid != null)
                      _amountRow('Paid on this bill',
                          'Rs ${paid.toStringAsFixed(0)}', C.textSub),
                    _amountRow('Give back', 'Rs ${total.toStringAsFixed(0)}',
                        AppColors.red,
                        big: true),
                    if (paid != null && total > paid + 1)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                            'Rs ${(total - paid).toStringAsFixed(0)} more than the customer paid. Check the price.',
                            style: const TextStyle(
                                color: AppColors.orange,
                                fontSize: 12,
                                fontWeight: FontWeight.w600)),
                      ),
                    const SizedBox(height: 16),
                    GestureDetector(
                      onTap: can ? ctrl.confirmReturn : null,
                      child: Container(
                        width: double.infinity,
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        decoration: BoxDecoration(
                            color: can ? AppColors.red : C.cardBorder,
                            borderRadius: BorderRadius.circular(10)),
                        child: Text(saving ? 'Saving…' : 'Return  (Enter)',
                            style: TextStyle(
                                color: can ? Colors.white : C.textMuted,
                                fontSize: 15,
                                fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ]),
                ),
              ),
            ]);
          }),
        ),
      ),
    );
  }

  Widget _billTile(ReturnBill? b, bool on) {
    final who = b == null
        ? ''
        : ctrl.customers
                .firstWhereOrNull((c) => c.id == b.sale.customerId)
                ?.name ??
            '';
    return GestureDetector(
      onTap: ctrl.returnSaving.value ? null : () => ctrl.selectReturnBill(b),
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
            color: on ? AppColors.primary.withOpacity(0.12) : C.bg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: on ? AppColors.primary : C.cardBorder)),
        child: Row(children: [
          Icon(
              on
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              size: 16,
              color: on ? AppColors.primary : C.textMuted),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
                b == null
                    ? 'No bill'
                    : [b.sale.invoiceNo, if (who.isNotEmpty) who].join('  ·  '),
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: C.text, fontSize: 13, fontWeight: FontWeight.w600)),
          ),
          if (b != null)
            Text(_date(b.sale.createdAt),
                style: TextStyle(color: C.textSub, fontSize: 12)),
        ]),
      ),
    );
  }

  Widget _methodChip(String label, Color color, String current) {
    final on = label == current;
    return Expanded(
      child: GestureDetector(
        onTap: ctrl.returnSaving.value
            ? null
            : () => ctrl.returnMethod.value = label,
        child: Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
              color: on ? color.withOpacity(0.18) : C.bg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                  color: on ? color : C.cardBorder, width: on ? 1.5 : 1)),
          child: Text(label,
              style: TextStyle(
                  color: on ? color : C.textSub,
                  fontSize: 13,
                  fontWeight: FontWeight.w700)),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  Held carts (R) — press 1-9 to bring one back
// ═══════════════════════════════════════════════════════════════════════════════

class _HeldModal extends StatelessWidget {
  _HeldModal();

  static final _digits = <LogicalKeyboardKey, int>{
    LogicalKeyboardKey.digit1: 0,
    LogicalKeyboardKey.digit2: 1,
    LogicalKeyboardKey.digit3: 2,
    LogicalKeyboardKey.digit4: 3,
    LogicalKeyboardKey.digit5: 4,
    LogicalKeyboardKey.digit6: 5,
    LogicalKeyboardKey.digit7: 6,
    LogicalKeyboardKey.digit8: 7,
    LogicalKeyboardKey.digit9: 8,
    LogicalKeyboardKey.numpad1: 0,
    LogicalKeyboardKey.numpad2: 1,
    LogicalKeyboardKey.numpad3: 2,
    LogicalKeyboardKey.numpad4: 3,
    LogicalKeyboardKey.numpad5: 4,
    LogicalKeyboardKey.numpad6: 5,
    LogicalKeyboardKey.numpad7: 6,
    LogicalKeyboardKey.numpad8: 7,
    LogicalKeyboardKey.numpad9: 8,
  };

  void _recall(PosController ctrl, int i) {
    ctrl.showHeldModal.value = false;
    ctrl.recallHeld(i);
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<PosController>();
    return _KeyModal(
      onKey: (e) {
        final k = e.logicalKey;
        if (k == LogicalKeyboardKey.escape ||
            ShortcutService.instance.actionFor(k) == PosAction.recall) {
          ctrl.showHeldModal.value = false;
          return true;
        }
        if (_isEnter(e) && ctrl.heldOrders.isNotEmpty) {
          _recall(ctrl, 0);
          return true;
        }
        final i = _digits[k];
        if (i != null && i < ctrl.heldOrders.length) {
          _recall(ctrl, i);
          return true;
        }
        return false;
      },
      child: Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          width: 380,
          decoration: BoxDecoration(
              color: C.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: C.cardBorder)),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            _modalHeader(
              icon: '⏸️',
              title: 'Held carts',
              onClose: () => ctrl.showHeldModal.value = false,
            ),
            Obx(() {
              if (ctrl.heldOrders.isEmpty) {
                return Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text('No held carts',
                        style: TextStyle(color: C.textSub, fontSize: 13)));
              }
              return ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 360),
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.all(10),
                  children: [
                    for (var i = 0; i < ctrl.heldOrders.length; i++)
                      _row(ctrl, i),
                  ],
                ),
              );
            }),
            Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                child: Text(
                    'Press 1-9 to bring a cart back  ·  Enter = first  ·  Esc = close',
                    style: TextStyle(color: C.textMuted, fontSize: 10.5))),
          ]),
        ),
      ),
    );
  }

  Widget _row(PosController ctrl, int i) {
    final items = ctrl.heldOrders[i];
    final total = items.fold<double>(0, (s, c) => s + c.subtotal);
    final names = items.map((c) => c.product.name).take(2).join(', ');
    return GestureDetector(
      onTap: () => _recall(ctrl, i),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
            color: C.bg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: C.cardBorder)),
        child: Row(children: [
          Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                  color: AppColors.orange.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(8)),
              child: Center(
                  child: Text('${i + 1}',
                      style: TextStyle(
                          color: AppColors.orange,
                          fontSize: 16,
                          fontWeight: FontWeight.w900)))),
          const SizedBox(width: 10),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(
                    '${items.length} item${items.length == 1 ? '' : 's'} · Rs ${total.toStringAsFixed(0)}',
                    style: TextStyle(
                        color: C.text,
                        fontSize: 13,
                        fontWeight: FontWeight.w700)),
                Text(names,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: C.textSub, fontSize: 11)),
              ])),
          Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(6)),
              child: const Text('Recall',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600))),
        ]),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  NEW: Weight / Amount entry modal for kg, g, ltr products
// ═══════════════════════════════════════════════════════════════════════════════

class _WeightModal extends StatelessWidget {
  _WeightModal();

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<PosController>();
    final keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '.', '0', '⌫'];

    return Obx(() {
      final p = ctrl.weightProduct.value;
      if (p == null) return const SizedBox.shrink();
      final byAmount = ctrl.weightByAmount.value;
      final qty = ctrl.weightPreviewQty;
      final amount = ctrl.weightPreviewAmount;
      final overStock = qty > p.stock && !ctrl.returnMode.value;
      final canAdd = qty > 0 && !overStock;

      return Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          width: 320,
          decoration: BoxDecoration(
              color: C.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: C.cardBorder)),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            // Header
            Container(
              padding: const EdgeInsets.fromLTRB(18, 16, 14, 14),
              decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: C.cardBorder))),
              child: Row(children: [
                Text(p.emoji, style: const TextStyle(fontSize: 22)),
                const SizedBox(width: 10),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(p.name,
                          style: TextStyle(
                              color: C.text,
                              fontSize: 14,
                              fontWeight: FontWeight.w700),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                      Text(
                          'Rs ${p.price.toStringAsFixed(0)} / ${p.unit}'
                          '   ·   ${p.stockLabel} ${p.unit} in stock',
                          style: TextStyle(color: C.textSub, fontSize: 11)),
                    ])),
                GestureDetector(
                    onTap: ctrl.closeWeightModal,
                    child:
                        Icon(Icons.close_rounded, color: C.textSub, size: 20)),
              ]),
            ),

            // By Weight / By Amount toggle
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
              child: Row(children: [
                Expanded(
                    child: _toggle(
                        label: 'By ${p.unit}',
                        active: !byAmount,
                        onTap: () {
                          ctrl.weightByAmount.value = false;
                          ctrl.weightInput.value = '';
                        })),
                const SizedBox(width: 8),
                Expanded(
                    child: _toggle(
                        label: 'By Rs',
                        active: byAmount,
                        onTap: () {
                          ctrl.weightByAmount.value = true;
                          ctrl.weightInput.value = '';
                        })),
              ]),
            ),

            // Big input display + live conversion
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(byAmount ? 'Amount (Rs)' : 'Weight (${p.unit})',
                        style: TextStyle(color: C.textSub, fontSize: 11)),
                    const SizedBox(height: 4),
                    Text(
                        ctrl.weightInput.value.isEmpty
                            ? '0'
                            : ctrl.weightInput.value,
                        style: TextStyle(
                            color: C.text,
                            fontSize: 30,
                            fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                          color: overStock
                              ? AppColors.red.withOpacity(0.08)
                              : AppColors.green.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(8)),
                      child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('${fmtQty(qty)} ${p.unit}',
                                style: TextStyle(
                                    color: overStock ? AppColors.red : C.text,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700)),
                            Text('Rs ${amount.toStringAsFixed(0)}',
                                style: TextStyle(
                                    color: overStock
                                        ? AppColors.red
                                        : AppColors.green,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800)),
                          ]),
                    ),
                    if (overStock) ...[
                      const SizedBox(height: 4),
                      Text('Only ${p.stockLabel} ${p.unit} available',
                          style: const TextStyle(
                              color: AppColors.red, fontSize: 10)),
                    ],
                  ]),
            ),

            // Quick presets
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                  children: (byAmount
                          ? ['50', '100', '200', '500']
                          : ['0.25', '0.5', '1', '2'])
                      .map((v) => Expanded(
                            child: GestureDetector(
                              onTap: () => ctrl.weightInput.value = v,
                              child: Container(
                                margin: const EdgeInsets.only(right: 6),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 8),
                                decoration: BoxDecoration(
                                    color: C.bg,
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: C.cardBorder)),
                                child: Text(byAmount ? 'Rs $v' : v,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                        color: C.textSub,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w500)),
                              ),
                            ),
                          ))
                      .toList()),
            ),

            // Keypad
            Padding(
              padding: const EdgeInsets.all(12),
              child: GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                    childAspectRatio: 1.9),
                itemCount: keys.length,
                itemBuilder: (_, i) {
                  final k = keys[i];
                  final isDel = k == '⌫';
                  return GestureDetector(
                    onTap: () {
                      final cur = ctrl.weightInput.value;
                      if (isDel) {
                        if (cur.isNotEmpty)
                          ctrl.weightInput.value =
                              cur.substring(0, cur.length - 1);
                      } else if (k == '.' && cur.contains('.')) {
                        return;
                      } else {
                        ctrl.weightInput.value = cur + k;
                      }
                    },
                    child: Container(
                      decoration: BoxDecoration(
                          color: isDel ? AppColors.red.withOpacity(0.1) : C.bg,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: C.cardBorder)),
                      child: Center(
                          child: Text(k,
                              style: TextStyle(
                                  color: isDel ? AppColors.red : C.text,
                                  fontSize: isDel ? 17 : 19,
                                  fontWeight: FontWeight.w600))),
                    ),
                  );
                },
              ),
            ),

            // Confirm
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
              child: GestureDetector(
                onTap: canAdd ? ctrl.confirmWeight : null,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  decoration: BoxDecoration(
                      color: canAdd ? AppColors.primary : C.bg,
                      borderRadius: BorderRadius.circular(10)),
                  child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.add_shopping_cart_rounded,
                            color: canAdd ? Colors.white : C.textMuted,
                            size: 17),
                        const SizedBox(width: 8),
                        Text('Add to Cart',
                            style: TextStyle(
                                color: canAdd ? Colors.white : C.textMuted,
                                fontSize: 14,
                                fontWeight: FontWeight.w700)),
                      ]),
                ),
              ),
            ),
          ]),
        ),
      );
    });
  }

  Widget _toggle(
          {required String label,
          required bool active,
          required VoidCallback onTap}) =>
      GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: active ? AppColors.primary.withOpacity(0.15) : C.bg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
                color: active ? AppColors.primary : C.cardBorder,
                width: active ? 1.5 : 1),
          ),
          child: Text(label,
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: active ? AppColors.primary : C.textSub,
                  fontSize: 12,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w400)),
        ),
      );
}

// ─── Payment modal (unchanged) ────────────────────────────────────────────────

// ═══════════════════════════════════════════════════════════════════════════════
//  Keyboard helpers for the modals
// ═══════════════════════════════════════════════════════════════════════════════

bool _isEnter(KeyEvent e) =>
    e.logicalKey == LogicalKeyboardKey.enter ||
    e.logicalKey == LogicalKeyboardKey.numpadEnter;

/// Wraps a modal so the physical keyboard drives it. [onKey] gets key-downs
/// and returns true when it used the key. An Enter that arrives within the
/// first moments is swallowed: it is the same Enter that opened the modal.
class _KeyModal extends StatefulWidget {
  final Widget child;
  final bool Function(KeyEvent e) onKey;
  final bool takeFocus;
  const _KeyModal(
      {required this.child, required this.onKey, this.takeFocus = true});

  @override
  State<_KeyModal> createState() => _KeyModalState();
}

class _KeyModalState extends State<_KeyModal> {
  final _node = FocusNode(debugLabel: 'pos-modal');
  final _opened = DateTime.now();

  @override
  void initState() {
    super.initState();
    if (widget.takeFocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _node.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: _node,
      onKeyEvent: (n, e) {
        if (e is! KeyDownEvent) return KeyEventResult.ignored;
        if (_isEnter(e) &&
            DateTime.now().difference(_opened).inMilliseconds < 300) {
          return KeyEventResult.handled;
        }
        return widget.onKey(e)
            ? KeyEventResult.handled
            : KeyEventResult.ignored;
      },
      child: widget.child,
    );
  }
}

/// The "cash received" box: starts with the bill, all selected. Type what
/// the customer gave and press Enter.
class _CashField extends StatefulWidget {
  final VoidCallback onSubmit;
  const _CashField({required this.onSubmit});
  @override
  State<_CashField> createState() => _CashFieldState();
}

class _CashFieldState extends State<_CashField> {
  final ctrl = Get.find<PosController>();
  final _tc = TextEditingController();
  final _fn = FocusNode(debugLabel: 'pos-cash-amount');
  Worker? _w;

  static String _fmt(double v) => v <= 0
      ? ''
      : (v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2));

  @override
  void initState() {
    super.initState();
    _tc.text = _fmt(ctrl.cashReceived.value);
    // quick-amount buttons change the value from outside
    _w = ever(ctrl.cashReceived, (double v) {
      final cur = double.tryParse(_tc.text) ?? 0;
      if ((cur - v).abs() > 0.001) {
        _tc.text = _fmt(v);
        _tc.selection =
            TextSelection(baseOffset: 0, extentOffset: _tc.text.length);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _fn.requestFocus();
      _tc.selection =
          TextSelection(baseOffset: 0, extentOffset: _tc.text.length);
    });
  }

  @override
  void dispose() {
    _w?.dispose();
    _fn.dispose();
    _tc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _tc,
      focusNode: _fn,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[\d.]'))],
      onChanged: (v) => ctrl.cashReceived.value = double.tryParse(v) ?? 0,
      // Enter from the touch keyboard; the physical Enter is handled by the
      // modal around this box (so it never fires twice).
      onEditingComplete: widget.onSubmit,
      style: const TextStyle(
          color: AppColors.green, fontSize: 26, fontWeight: FontWeight.w800),
      decoration: InputDecoration(
        prefixText: 'Rs  ',
        prefixStyle: TextStyle(
            color: C.textSub, fontSize: 18, fontWeight: FontWeight.w600),
        hintText: '0',
        hintStyle: TextStyle(color: C.textMuted, fontSize: 26),
        filled: true,
        fillColor: C.bg,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: C.cardBorder)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: C.cardBorder)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: AppColors.green, width: 2)),
      ),
    );
  }
}

class _PaymentModal extends StatelessWidget {
  _PaymentModal();

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<PosController>();
    return Obx(() {
      final type = ctrl.checkoutType.value;
      final total = ctrl.total;
      return _KeyModal(
        takeFocus: type != CheckoutType.cash, // cash: the amount box has it
        onKey: (e) {
          if (_isEnter(e)) {
            _submit(ctrl, type, total);
            return true;
          }
          if (e.logicalKey == LogicalKeyboardKey.escape) {
            ctrl.showPaymentModal.value = false;
            return true;
          }
          return false;
        },
        child: Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            width: 420,
            decoration: BoxDecoration(
                color: C.card,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: C.cardBorder)),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              _modalHeader(
                icon: type == CheckoutType.cash
                    ? '💵'
                    : type == CheckoutType.online
                        ? '📱'
                        : '📒',
                title: type == CheckoutType.cash
                    ? 'Cash Payment'
                    : type == CheckoutType.online
                        ? 'Online Payment'
                        : 'Kata (Credit)',
                onClose: () => ctrl.showPaymentModal.value = false,
              ),
              Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(children: [
                    _amountRow(
                        'Amount Due', 'Rs ${total.toStringAsFixed(0)}', C.text,
                        big: true),
                    const SizedBox(height: 16),
                    if (type == CheckoutType.cash) ...[
                      _sectionLabel('Cash Received'),
                      const SizedBox(height: 6),
                      _CashField(onSubmit: () => _submit(ctrl, type, total)),
                      const SizedBox(height: 8),
                      Row(
                          children: _quickAmounts(total)
                              .map((amt) => Expanded(
                                  child: GestureDetector(
                                      onTap: () {
                                        ctrl.cashReceived.value = amt;
                                        ctrl.numpadValue.value =
                                            amt.toStringAsFixed(0);
                                      },
                                      child: Container(
                                          margin:
                                              const EdgeInsets.only(right: 6),
                                          padding: const EdgeInsets.symmetric(
                                              vertical: 7),
                                          decoration: BoxDecoration(
                                              color: C.bg,
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                              border: Border.all(
                                                  color: C.cardBorder)),
                                          child: Text(
                                              'Rs ${amt.toStringAsFixed(0)}',
                                              textAlign: TextAlign.center,
                                              style: TextStyle(
                                                  color: C.textSub,
                                                  fontSize: 11))))))
                              .toList()),
                      const SizedBox(height: 12),
                      if (ctrl.cashReceived.value > 0) _changeRow(ctrl.change),
                    ],
                    if (type == CheckoutType.online) ...[
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                            color: AppColors.primary.withOpacity(0.06),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                                color: AppColors.primary.withOpacity(0.25))),
                        child: Row(children: [
                          const Text('📱', style: TextStyle(fontSize: 20)),
                          const SizedBox(width: 12),
                          Expanded(
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                Text('Online Payment',
                                    style: TextStyle(
                                        color: C.text,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600)),
                                Text('EasyPaisa / JazzCash / Bank Transfer',
                                    style: TextStyle(
                                        color: C.textSub, fontSize: 11)),
                              ])),
                          Text('Rs ${total.toStringAsFixed(0)}',
                              style: const TextStyle(
                                  color: AppColors.primary,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800)),
                        ]),
                      ),
                    ],
                    if (type == CheckoutType.kata) ...[
                      if (ctrl.selectedCustomer.value != null) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                              color: AppColors.orange.withOpacity(0.06),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                  color: AppColors.orange.withOpacity(0.25))),
                          child: Row(children: [
                            Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                    color: AppColors.orange.withOpacity(0.12),
                                    shape: BoxShape.circle),
                                child: Center(
                                    child: Text(
                                        ctrl.selectedCustomer.value!.initials,
                                        style: TextStyle(
                                            color: AppColors.orange,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700)))),
                            const SizedBox(width: 10),
                            Expanded(
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                  Text(ctrl.selectedCustomer.value!.name,
                                      style: TextStyle(
                                          color: C.text,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600)),
                                  Text(
                                      'Current Kata: Rs ${ctrl.selectedCustomer.value!.kataBalance.toStringAsFixed(0)}',
                                      style: TextStyle(
                                          color: AppColors.orange,
                                          fontSize: 11)),
                                ])),
                          ]),
                        ),
                        const SizedBox(height: 14),
                      ],
                      _sectionLabel('Kata Amount (full or partial)'),
                      const SizedBox(height: 6),
                      _tapableAmount(
                          value:
                              'Rs ${ctrl.kataAmount.value.toStringAsFixed(0)}',
                          hint: false,
                          onTap: () =>
                              ctrl.openNumpad('kata', ctrl.kataAmount.value),
                          color: AppColors.orange),
                      const SizedBox(height: 8),
                      Row(children: [
                        _splitBtn('Full', total, ctrl),
                        const SizedBox(width: 6),
                        _splitBtn('Half', total / 2, ctrl),
                        const SizedBox(width: 6),
                        _splitBtn('Rs 500', 500, ctrl),
                        const SizedBox(width: 6),
                        _splitBtn('Rs 1,000', 1000, ctrl),
                      ]),
                      if (ctrl.kataAmount.value < total &&
                          ctrl.kataAmount.value > 0) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                              color: AppColors.primary.withOpacity(0.06),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                  color: AppColors.primary.withOpacity(0.25))),
                          child: Column(children: [
                            _amountRow(
                                'Kata portion',
                                'Rs ${ctrl.kataAmount.value.toStringAsFixed(0)}',
                                AppColors.orange),
                            const SizedBox(height: 4),
                            _amountRow(
                                'Cash portion',
                                'Rs ${ctrl.cashPortion.toStringAsFixed(0)}',
                                AppColors.green),
                          ]),
                        ),
                      ],
                    ],
                    const SizedBox(height: 18),
                    _confirmButton(ctrl, type, total),
                    const SizedBox(height: 8),
                    Text(
                        type == CheckoutType.cash
                            ? 'Type the amount  ·  Enter = complete sale  ·  Esc = back'
                            : 'Enter = complete sale  ·  Esc = back',
                        style: TextStyle(color: C.textMuted, fontSize: 10.5)),
                  ])),
            ]),
          ),
        ),
      );
    });
  }

  /// Enter pressed in the payment box.
  void _submit(PosController ctrl, CheckoutType type, double total) {
    if (_canConfirm(ctrl, type, total)) {
      ctrl.completeSale();
      return;
    }
    if (type == CheckoutType.cash) {
      final short = total - ctrl.cashReceived.value;
      Get.snackbar(
          '⚠️ Amount Short',
          'Customer gave Rs ${ctrl.cashReceived.value.toStringAsFixed(0)}; '
              'Rs ${short.toStringAsFixed(0)} more needed',
          backgroundColor: const Color(0xFF2A1E00),
          colorText: const Color(0xFFFFB020),
          duration: const Duration(seconds: 2));
    }
  }

  Widget _splitBtn(String label, double amount, PosController ctrl) => Expanded(
        child: GestureDetector(
          onTap: () {
            ctrl.kataAmount.value = amount.clamp(0, ctrl.total);
            ctrl.numpadValue.value = amount.toStringAsFixed(0);
          },
          child: Container(
              padding: const EdgeInsets.symmetric(vertical: 7),
              decoration: BoxDecoration(
                  color: C.bg,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: C.cardBorder)),
              child: Text(label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: C.textSub,
                      fontSize: 10,
                      fontWeight: FontWeight.w500))),
        ),
      );

  bool _canConfirm(PosController ctrl, CheckoutType type, double total) {
    if (type == CheckoutType.cash) return ctrl.cashReceived.value >= total;
    if (type == CheckoutType.online) return true;
    if (type == CheckoutType.kata) return ctrl.kataAmount.value > 0;
    return false;
  }

  Widget _confirmButton(PosController ctrl, CheckoutType type, double total) {
    final can = _canConfirm(ctrl, type, total);
    final label = type == CheckoutType.kata ? 'Add to Kata' : 'Complete Sale';
    final color =
        type == CheckoutType.kata ? AppColors.orange : AppColors.green;
    return GestureDetector(
      onTap: can ? ctrl.completeSale : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
            color: can ? color : C.card,
            borderRadius: BorderRadius.circular(10)),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(
              type == CheckoutType.kata
                  ? Icons.book_rounded
                  : Icons.check_circle_rounded,
              color: can ? Colors.white : C.textMuted,
              size: 18),
          const SizedBox(width: 8),
          Text(label,
              style: TextStyle(
                  color: can ? Colors.white : C.textMuted,
                  fontSize: 15,
                  fontWeight: FontWeight.w700)),
        ]),
      ),
    );
  }

  List<double> _quickAmounts(double total) {
    final r = (total / 100).ceil() * 100.0;
    return [total, r, r + 100, r + 500].toSet().toList();
  }

  Widget _changeRow(double change) => AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
            color: change >= 0
                ? AppColors.green.withOpacity(0.08)
                : AppColors.red.withOpacity(0.08),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
                color: change >= 0
                    ? AppColors.green.withOpacity(0.3)
                    : AppColors.red.withOpacity(0.3))),
        child:
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(change >= 0 ? 'Change to Return' : 'Amount Short',
              style: TextStyle(
                  color: change >= 0 ? AppColors.green : AppColors.red,
                  fontSize: 13,
                  fontWeight: FontWeight.w600)),
          Text('Rs ${change.abs().toStringAsFixed(0)}',
              style: TextStyle(
                  color: change >= 0 ? AppColors.green : AppColors.red,
                  fontSize: 16,
                  fontWeight: FontWeight.w800)),
        ]),
      );
}

// ─── Receipt modal ────────────────────────────────────────────────────────────

class _ReceiptModal extends StatelessWidget {
  _ReceiptModal();

  /// Enter: print the receipt and start the next sale at once.
  Future<void> _printAndNew(PosController ctrl) async {
    if (!ctrl.showReceiptModal.value) return; // already closed (double Enter)
    final sale = ctrl.lastSale.value;
    final items = ctrl.lastSaleItems.toList();
    ctrl.showReceiptModal.value = false; // new sale is ready right away
    if (sale == null) return;
    try {
      await ReceiptService.instance.printReceipt(sale: sale, items: items);
    } catch (e) {
      Get.snackbar('🖨️ Print failed', e.toString(),
          backgroundColor: const Color(0xFF2A1A1A),
          colorText: const Color(0xFFFF4D6A));
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<PosController>();
    return _KeyModal(
      onKey: (e) {
        if (_isEnter(e)) {
          _printAndNew(ctrl);
          return true;
        }
        if (e.logicalKey == LogicalKeyboardKey.escape) {
          ctrl.showReceiptModal.value = false; // new sale without printing
          return true;
        }
        return false;
      },
      child: Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          width: 380,
          constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.85),
          decoration: BoxDecoration(
              color: C.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: C.cardBorder)),
          child: Obx(() {
            final sale = ctrl.lastSale.value;
            final items = ctrl.lastSaleItems.toList();
            if (sale == null) return const SizedBox.shrink();
            return Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                  padding: const EdgeInsets.all(20),
                  child: Column(children: [
                    Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                            color: AppColors.green.withOpacity(0.12),
                            shape: BoxShape.circle),
                        child: const Center(
                            child: Text('✅', style: TextStyle(fontSize: 22)))),
                    const SizedBox(height: 10),
                    Text('Sale Complete!',
                        style: TextStyle(
                            color: C.text,
                            fontSize: 17,
                            fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text(sale.invoiceNo,
                        style: TextStyle(color: C.textSub, fontSize: 12)),
                  ])),
              Divider(color: C.cardBorder, height: 1),
              Flexible(
                  child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(children: [
                  // ── CHANGED: qtyLabel so 0.5 kg doesn't print ×0.5000
                  ...items.map((item) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(children: [
                        Expanded(
                            child: Text('${item.productName} ×${item.qtyLabel}',
                                style:
                                    TextStyle(color: C.textSub, fontSize: 12))),
                        Text('Rs ${item.subtotal.toStringAsFixed(0)}',
                            style: TextStyle(
                                color: C.text,
                                fontSize: 12,
                                fontWeight: FontWeight.w600)),
                      ]))),
                  Divider(color: C.cardBorder, height: 14),
                  if (sale.discountAmount > 0)
                    _receiptRow(
                        'Discount',
                        '- Rs ${sale.discountAmount.toStringAsFixed(0)}',
                        AppColors.green),
                  _receiptRow(
                      'Total', 'Rs ${sale.total.toStringAsFixed(0)}', C.text,
                      bold: true),
                  _receiptRow(
                      'Paid (${sale.paymentMethod})',
                      'Rs ${sale.cashReceived.toStringAsFixed(0)}',
                      AppColors.primary),
                  if (sale.change > 0)
                    _receiptRow(
                        'Change',
                        'Rs ${sale.change.toStringAsFixed(0)}',
                        AppColors.green),
                ]),
              )),
              Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('Enter = print & new sale  ·  Esc = new sale',
                      style: TextStyle(color: C.textMuted, fontSize: 10.5))),
              Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                  child: Row(children: [
                    Expanded(
                        child: GestureDetector(
                      onTap: () => ReceiptService.instance
                          .printReceipt(sale: sale, items: items),
                      child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          margin: const EdgeInsets.only(right: 8),
                          decoration: BoxDecoration(
                              color: C.bg,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: C.cardBorder)),
                          child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.print_rounded,
                                    color: C.textSub, size: 16),
                                SizedBox(width: 6),
                                Text('Print',
                                    style: TextStyle(
                                        color: C.textSub,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600)),
                              ])),
                    )),
                    Expanded(
                        child: GestureDetector(
                      onTap: () => ReceiptService.instance
                          .savePdf(sale: sale, items: items),
                      child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          margin: const EdgeInsets.only(right: 8),
                          decoration: BoxDecoration(
                              color: C.bg,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: C.cardBorder)),
                          child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.picture_as_pdf_rounded,
                                    color: C.textSub, size: 16),
                                SizedBox(width: 6),
                                Text('Save PDF',
                                    style: TextStyle(
                                        color: C.textSub,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600)),
                              ])),
                    )),
                    Expanded(
                        child: GestureDetector(
                      onTap: () => ctrl.showReceiptModal.value = false,
                      child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.circular(10)),
                          child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.add_rounded,
                                    color: Colors.white, size: 16),
                                SizedBox(width: 6),
                                Text('New Sale',
                                    style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700)),
                              ])),
                    )),
                  ])),
            ]);
          }),
        ),
      ),
    );
  }

  Widget _receiptRow(String label, String value, Color vc,
          {bool bold = false}) =>
      Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child:
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(label, style: TextStyle(color: C.textSub, fontSize: 12)),
            Text(value,
                style: TextStyle(
                    color: vc,
                    fontSize: 12,
                    fontWeight: bold ? FontWeight.w800 : FontWeight.w500)),
          ]));
}

// ─── Customer modal (unchanged) ───────────────────────────────────────────────

class _CustomerModal extends StatelessWidget {
  _CustomerModal();

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<PosController>();
    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        width: 380,
        constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.75),
        decoration: BoxDecoration(
            color: C.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: C.cardBorder)),
        child: Obx(() {
          final adding = ctrl.addingCustomer.value;
          return Column(mainAxisSize: MainAxisSize.min, children: [
            _modalHeader(
                icon: adding ? '➕' : '👥',
                title: adding ? 'Add Customer' : 'Select Customer',
                onClose: () => ctrl.showCustomerModal.value = false),
            if (adding)
              _AddCustomerForm(ctrl: ctrl)
            else ...[
              _customerSearchBar(ctrl),
              Divider(color: C.cardBorder, height: 1),
              Flexible(child: _CustomerList(ctrl: ctrl)),
            ],
          ]);
        }),
      ),
    );
  }
}

/// Search box + "Add" button at the top of the customer popup.
Widget _customerSearchBar(PosController ctrl) => Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      child: Row(children: [
        Expanded(
          child: TextField(
            controller: ctrl.customerSearchController,
            onChanged: (v) => ctrl.customerSearch.value = v,
            style: TextStyle(color: C.text, fontSize: 13),
            decoration: InputDecoration(
              hintText: 'Search by name or phone...',
              hintStyle: TextStyle(color: C.textMuted, fontSize: 13),
              prefixIcon:
                  Icon(Icons.search_rounded, color: C.textSub, size: 16),
              filled: true,
              fillColor: C.bg,
              contentPadding: const EdgeInsets.symmetric(vertical: 10),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: C.cardBorder)),
              enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: C.cardBorder)),
              focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: AppColors.primary)),
            ),
          ),
        ),
        const SizedBox(width: 8),
        ElevatedButton.icon(
          onPressed: ctrl.startAddCustomer,
          icon: const Icon(Icons.person_add_alt_1_rounded, size: 16),
          label: const Text('Add'),
          style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8))),
        ),
      ]),
    );

/// The list. Rebuilds by itself when a customer is added anywhere.
class _CustomerList extends StatelessWidget {
  final PosController ctrl;
  const _CustomerList({required this.ctrl});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final list = ctrl.filteredCustomers;
      final selectedId = ctrl.selectedCustomer.value?.id;
      if (list.isEmpty) {
        return Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('No customer found',
                style: TextStyle(color: C.textSub, fontSize: 13)),
            const SizedBox(height: 10),
            TextButton.icon(
              onPressed: ctrl.startAddCustomer,
              icon: const Icon(Icons.person_add_alt_1_rounded, size: 16),
              label: const Text('Add as new customer'),
            ),
          ]),
        );
      }
      return ListView.separated(
        padding: const EdgeInsets.symmetric(vertical: 6),
        shrinkWrap: true,
        itemCount: list.length,
        separatorBuilder: (_, __) => Divider(color: C.cardBorder, height: 1),
        itemBuilder: (_, i) {
          final c = list[i];
          final isSelected = selectedId == c.id;
          return GestureDetector(
            onTap: () => ctrl.selectCustomer(c),
            child: Container(
              color: isSelected
                  ? AppColors.primary.withOpacity(0.06)
                  : Colors.transparent,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              child: Row(children: [
                Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                        color: AppColors.primary.withOpacity(0.1),
                        shape: BoxShape.circle),
                    child: Center(
                        child: Text(c.initials,
                            style: const TextStyle(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w700)))),
                const SizedBox(width: 12),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(c.name,
                          style: TextStyle(
                              color: C.text,
                              fontSize: 13,
                              fontWeight: FontWeight.w500)),
                      Text(c.phone,
                          style: TextStyle(color: C.textSub, fontSize: 11)),
                    ])),
                if (c.kataBalance > 0)
                  Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                          color: AppColors.orange.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(4)),
                      child: Text('Rs ${c.kataBalance.toStringAsFixed(0)}',
                          style: const TextStyle(
                              color: AppColors.orange,
                              fontSize: 10,
                              fontWeight: FontWeight.w600))),
                if (isSelected)
                  const Padding(
                      padding: EdgeInsets.only(left: 8),
                      child: Icon(Icons.check_circle_rounded,
                          color: AppColors.primary, size: 18)),
              ]),
            ),
          );
        },
      );
    });
  }
}

/// Quick "new customer" form inside the popup. Name is required.
/// Enter moves to the next box; Enter in the last box saves.
class _AddCustomerForm extends StatefulWidget {
  final PosController ctrl;
  const _AddCustomerForm({required this.ctrl});

  @override
  State<_AddCustomerForm> createState() => _AddCustomerFormState();
}

class _AddCustomerFormState extends State<_AddCustomerForm> {
  final _nameF = FocusNode();
  final _phoneF = FocusNode();
  final _addrF = FocusNode();

  PosController get ctrl => widget.ctrl;

  @override
  void dispose() {
    _nameF.dispose();
    _phoneF.dispose();
    _addrF.dispose();
    super.dispose();
  }

  Widget _field(TextEditingController c, String label, IconData icon,
          {required FocusNode focus,
          bool autofocus = false,
          TextInputType type = TextInputType.text,
          TextInputAction action = TextInputAction.next,
          required void Function(String) onSubmit}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        // Enter (physical keyboard) is taken here: next box, or save on the
        // last one. Esc = back. The touch keyboard's Enter comes through
        // onEditingComplete.
        child: Focus(
          canRequestFocus: false,
          skipTraversal: true,
          onKeyEvent: (n, e) {
            if (e is! KeyDownEvent) return KeyEventResult.ignored;
            if (_isEnter(e)) {
              onSubmit(c.text);
              return KeyEventResult.handled;
            }
            if (e.logicalKey == LogicalKeyboardKey.escape) {
              ctrl.addingCustomer.value = false;
              return KeyEventResult.handled;
            }
            return KeyEventResult.ignored;
          },
          child: TextField(
            controller: c,
            focusNode: focus,
            autofocus: autofocus,
            keyboardType: type,
            textInputAction: action,
            onEditingComplete: () => onSubmit(c.text),
            style: TextStyle(color: C.text, fontSize: 13),
            decoration: InputDecoration(
              labelText: label,
              labelStyle: TextStyle(color: C.textSub, fontSize: 12),
              prefixIcon: Icon(icon, color: C.textSub, size: 16),
              filled: true,
              fillColor: C.bg,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(vertical: 11),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: C.cardBorder)),
              enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: C.cardBorder)),
              focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: AppColors.primary)),
            ),
          ),
        ),
      );

  /// Last Enter: save (a missing name sends the cursor back to the name).
  void _save() {
    if (ctrl.newCustName.text.trim().isEmpty) _nameF.requestFocus();
    ctrl.saveNewCustomer();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        _field(ctrl.newCustName, 'Name *', Icons.person_rounded,
            focus: _nameF,
            autofocus: true,
            onSubmit: (_) => _phoneF.requestFocus()),
        _field(ctrl.newCustPhone, 'Phone (optional)', Icons.phone_rounded,
            focus: _phoneF,
            type: TextInputType.phone,
            onSubmit: (_) => _addrF.requestFocus()),
        _field(ctrl.newCustAddress, 'Address (optional)',
            Icons.location_on_rounded,
            focus: _addrF,
            action: TextInputAction.done,
            onSubmit: (_) => _save()),
        const SizedBox(height: 4),
        Row(children: [
          Expanded(
            child: OutlinedButton(
              onPressed: () => ctrl.addingCustomer.value = false,
              style: OutlinedButton.styleFrom(
                  side: BorderSide(color: C.cardBorder),
                  padding: const EdgeInsets.symmetric(vertical: 13)),
              child: Text('Back', style: TextStyle(color: C.textSub)),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: ElevatedButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.check_rounded, size: 16),
              label: const Text('Save & Select'),
              style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 13)),
            ),
          ),
        ]),
      ]),
    );
  }
}

// ─── Numpad modal — CHANGE 6: label for price_ / qty_ target ─────────────────

class _NumpadModal extends StatelessWidget {
  _NumpadModal();

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<PosController>();
    final keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '.', '0', '⌫'];

    return _KeyModal(
      onKey: (e) {
        final k = e.logicalKey;
        if (_isEnter(e) || k == LogicalKeyboardKey.escape) {
          ctrl.showNumpad.value = false;
          return true;
        }
        if (k == LogicalKeyboardKey.backspace) {
          ctrl.appendNumpad('⌫');
          return true;
        }
        if (ctrl.numpadTarget.value == 'discount') {
          if (k == LogicalKeyboardKey.keyR) {
            ctrl.setDiscountMode(amount: true); // R = Rs
            return true;
          }
          if (k == LogicalKeyboardKey.keyP) {
            ctrl.setDiscountMode(amount: false); // P = percent
            return true;
          }
        }
        final ch = e.character;
        if (ch != null && ch.length == 1 && '0123456789.'.contains(ch)) {
          ctrl.appendNumpad(ch);
          return true;
        }
        return false;
      },
      child: Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          width: 280,
          decoration: BoxDecoration(
              color: C.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: C.cardBorder)),
          child: Obx(() => Column(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
                  decoration: BoxDecoration(
                      border: Border(bottom: BorderSide(color: C.cardBorder))),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          // ── CHANGE 6: label per target, qty_ added ──────────
                          ctrl.numpadTarget.value == 'cash'
                              ? 'Cash Received'
                              : ctrl.numpadTarget.value == 'kata'
                                  ? 'Kata Amount'
                                  : ctrl.numpadTarget.value.startsWith('price_')
                                      ? 'Sale Price (Rs)'
                                      : ctrl.numpadTarget.value
                                              .startsWith('qty_')
                                          ? 'Quantity'
                                          : ctrl.discountIsAmount.value
                                              ? 'Discount (Rs)'
                                              : 'Discount %',
                          style: TextStyle(color: C.textSub, fontSize: 11),
                        ),
                        const SizedBox(height: 6),
                        Text(
                            ctrl.numpadValue.value.isEmpty
                                ? '0'
                                : ctrl.numpadValue.value,
                            style: TextStyle(
                                color: C.text,
                                fontSize: 32,
                                fontWeight: FontWeight.w700)),
                      ]),
                ),
                // Discount can be a percent or a fixed Rs amount.
                if (ctrl.numpadTarget.value == 'discount')
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                    child: Row(children: [
                      _discModeBtn(
                          ctrl, '%', !ctrl.discountIsAmount.value, false),
                      const SizedBox(width: 8),
                      _discModeBtn(
                          ctrl, 'Rs', ctrl.discountIsAmount.value, true),
                    ]),
                  ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            crossAxisSpacing: 8,
                            mainAxisSpacing: 8,
                            childAspectRatio: 1.6),
                    itemCount: keys.length,
                    itemBuilder: (_, i) {
                      final k = keys[i];
                      final isDel = k == '⌫';
                      return GestureDetector(
                        onTap: () => ctrl.appendNumpad(k),
                        child: Container(
                          decoration: BoxDecoration(
                              color:
                                  isDel ? AppColors.red.withOpacity(0.1) : C.bg,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: C.cardBorder)),
                          child: Center(
                              child: Text(k,
                                  style: TextStyle(
                                      color: isDel ? AppColors.red : C.text,
                                      fontSize: isDel ? 18 : 20,
                                      fontWeight: FontWeight.w600))),
                        ),
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
                  child: GestureDetector(
                    onTap: () => ctrl.showNumpad.value = false,
                    child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(10)),
                        child: const Text('Done',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w700))),
                  ),
                ),
              ])),
        ),
      ),
    );
  }
}

Widget _discModeBtn(PosController ctrl, String label, bool on, bool amount) =>
    Expanded(
      child: GestureDetector(
        onTap: () => ctrl.setDiscountMode(amount: amount),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: on ? AppColors.primary : C.bg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: on ? AppColors.primary : C.cardBorder),
          ),
          child: Center(
              child: Text(label,
                  style: TextStyle(
                      color: on ? Colors.white : C.textSub,
                      fontSize: 14,
                      fontWeight: FontWeight.w700))),
        ),
      ),
    );

// ─── Shared helpers (unchanged) ───────────────────────────────────────────────

Widget _modalHeader(
        {required String icon,
        required String title,
        required VoidCallback onClose}) =>
    Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 14, 14),
      decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: C.cardBorder))),
      child: Row(children: [
        Text(icon, style: const TextStyle(fontSize: 20)),
        const SizedBox(width: 10),
        Text(title,
            style: TextStyle(
                color: C.text, fontSize: 15, fontWeight: FontWeight.w700)),
        const Spacer(),
        GestureDetector(
            onTap: onClose,
            child: Icon(Icons.close_rounded, color: C.textSub, size: 20)),
      ]),
    );

Widget _sectionLabel(String t) => Align(
    alignment: Alignment.centerLeft,
    child: Text(t,
        style: TextStyle(
            color: C.textSub, fontSize: 11, fontWeight: FontWeight.w600)));

Widget _amountRow(String label, String value, Color vc, {bool big = false}) =>
    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(label, style: TextStyle(color: C.textSub, fontSize: big ? 13 : 12)),
      Text(value,
          style: TextStyle(
              color: vc,
              fontSize: big ? 20 : 13,
              fontWeight: big ? FontWeight.w800 : FontWeight.w600)),
    ]);

Widget _tapableAmount(
        {required String value,
        required bool hint,
        required VoidCallback onTap,
        Color color = AppColors.primary}) =>
    GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
            color: C.bg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: color.withOpacity(0.4))),
        child: Row(children: [
          Text(value,
              style: TextStyle(
                  color: hint ? C.textMuted : C.text,
                  fontSize: 15,
                  fontWeight: FontWeight.w600)),
          const Spacer(),
          Icon(Icons.dialpad_rounded, color: color, size: 18),
        ]),
      ),
    );
