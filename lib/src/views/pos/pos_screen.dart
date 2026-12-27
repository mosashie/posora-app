import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:get/get.dart';
import 'package:posora/src/controllers/pos_controller.dart';
import 'package:posora/src/models/app_models.dart';
import 'package:posora/src/theme/ai_app_theme.dart';
import 'package:posora/src/utils/scanner_services.dart';
import 'package:posora/src/services/price_code_service.dart';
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
  @override
  void initState() {
    super.initState();
    final pos = Get.find<PosController>();
    // Scanning works while the product search box (or nothing) has focus;
    // typing in other fields (customer name, phone ...) is never touched.
    ScannerService.to.setDefault(pos.onScanResult,
        passThroughTextFields: true, scanField: pos.searchFocus);
  }

  @override
  void dispose() {
    ScannerService.to.clearDefault();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        LayoutBuilder(builder: (_, c) {
          if (c.maxWidth < 800) return const _NarrowLayout();
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 3, child: _ProductPanel()),
              SizedBox(width: 360, child: _CartPanel()),
            ],
          );
        }),
        const _ModalLayer(),
      ],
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
              child: TextField(
                controller: ctrl.searchController,
                focusNode: ctrl.searchFocus,
                onChanged: ctrl.onSearchChanged,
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
        // ── Filter chips: Scanned · All · Sold Today · categories ──────────
        Obx(() => SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Row(
                children: ctrl.filters.map((f) {
                  final isSelected = ctrl.panelFilter.value == f.key;
                  return GestureDetector(
                    onTap: () => ctrl.setFilter(f.key),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      margin: const EdgeInsets.only(right: 8),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 7),
                      decoration: BoxDecoration(
                        color: isSelected ? AppColors.primary : C.card,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                            color:
                                isSelected ? AppColors.primary : C.cardBorder,
                            width: isSelected ? 1.5 : 1),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        if (f.key == 'scan') ...[
                          Icon(Icons.qr_code_scanner_rounded,
                              size: 14,
                              color: isSelected ? Colors.white : C.textSub),
                          const SizedBox(width: 5),
                        ],
                        Text(f.label,
                            style: TextStyle(
                                color: isSelected ? Colors.white : C.textSub,
                                fontSize: 12,
                                fontWeight: isSelected
                                    ? FontWeight.w600
                                    : FontWeight.w400)),
                      ]),
                    ),
                  );
                }).toList(),
              ),
            )),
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

    _workers.add(ever(ctrl.panelFilter, top));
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
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _fillIfShort(more));

      if (products.isEmpty) {
        if (!scanView && loading) {
          return const Center(
              child: CircularProgressIndicator(color: AppColors.primary));
        }
        return Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(scanView ? Icons.qr_code_scanner_rounded : Icons.search_off_rounded,
              size: 46, color: C.textMuted),
          const SizedBox(height: 12),
          Text(scanView ? 'Scan a product to add it to the cart' : 'No products found',
              style: TextStyle(
                  color: C.textSub, fontSize: 14, fontWeight: FontWeight.w600)),
          if (scanView) ...[
            const SizedBox(height: 6),
            Text('Tap All, Sold Today or a category above to browse products',
                style: TextStyle(color: C.textMuted, fontSize: 12)),
          ],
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
          final isOut =
              widget.product.stock <= 0 || remaining <= 0 || isExpired;
          // Read here (inside Obx) so the card follows the Settings key.
          final code =
              PriceCodeService.instance.encode(widget.product.costPrice);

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
                                constraints:
                                    const BoxConstraints(minWidth: 20),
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
                            // Cost price in the shop's private code
                            // (no title, so a customer cannot tell what it is).
                            Expanded(
                              child: code.isEmpty
                                  ? const SizedBox.shrink()
                                  : Align(
                                      alignment: Alignment.centerRight,
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(code,
                                            style: TextStyle(
                                                color: isOut
                                                    ? C.textMuted
                                                    : AppColors.orange,
                                                fontSize: 19,
                                                fontWeight: FontWeight.w900,
                                                letterSpacing: 1)),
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
                                    color:
                                        isOut ? C.textMuted : AppColors.green,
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
        _CartHeader(),
        _CustomerSelector(),
        Divider(color: C.cardBorder, height: 1),
        Expanded(child: _CartItems()),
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
                onTap: () => _showHeldDialog(context, ctrl),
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

  void _showHeldDialog(BuildContext ctx, PosController ctrl) {
    showDialog(
        context: ctx,
        builder: (_) => Dialog(
              backgroundColor: Colors.transparent,
              child: Container(
                width: 340,
                decoration: BoxDecoration(
                    color: C.card,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: C.cardBorder)),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 16, 14, 14),
                    child: Row(children: [
                      Text('Held Orders',
                          style: TextStyle(
                              color: C.text,
                              fontSize: 15,
                              fontWeight: FontWeight.w700)),
                      Spacer(),
                      GestureDetector(
                          onTap: () => Get.back(),
                          child: Icon(Icons.close_rounded,
                              color: C.textSub, size: 18)),
                    ]),
                  ),
                  Divider(color: C.cardBorder, height: 1),
                  Obx(() => Column(
                        children: ctrl.heldOrders.asMap().entries.map((e) {
                          final total =
                              e.value.fold<double>(0, (s, i) => s + i.subtotal);
                          return ListTile(
                            leading: Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                    color: AppColors.orange.withOpacity(0.12),
                                    borderRadius: BorderRadius.circular(8)),
                                child: Center(
                                    child: Text('${e.key + 1}',
                                        style: TextStyle(
                                            color: AppColors.orange,
                                            fontWeight: FontWeight.w700)))),
                            title: Text(
                                'Sale #${e.key + 1} · ${e.value.length} items',
                                style: TextStyle(color: C.text, fontSize: 13)),
                            subtitle: Text('Rs ${total.toStringAsFixed(0)}',
                                style:
                                    TextStyle(color: C.textSub, fontSize: 12)),
                            trailing: GestureDetector(
                                onTap: () {
                                  ctrl.recallHeld(e.key);
                                  Get.back();
                                },
                                child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 6),
                                    decoration: BoxDecoration(
                                        color: AppColors.primary,
                                        borderRadius: BorderRadius.circular(6)),
                                    child: const Text('Recall',
                                        style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600)))),
                          );
                        }).toList(),
                      )),
                  const SizedBox(height: 8),
                ]),
              ),
            ));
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

class _CartItems extends StatelessWidget {
  _CartItems();
  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<PosController>();
    return Obx(() {
      if (ctrl.cart.isEmpty) {
        return Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('🛒', style: TextStyle(fontSize: 36)),
          const SizedBox(height: 10),
          Text('Cart is empty',
              style: TextStyle(color: C.textSub, fontSize: 13)),
          const SizedBox(height: 4),
          Text('Tap a product or scan barcode',
              style: TextStyle(color: C.textMuted, fontSize: 11)),
        ]));
      }
      return ListView.separated(
        padding: const EdgeInsets.symmetric(vertical: 4),
        itemCount: ctrl.cart.length,
        separatorBuilder: (_, __) =>
            Divider(color: C.cardBorder.withOpacity(0.5), height: 1),
        itemBuilder: (_, i) => _CartRow(item: ctrl.cart[i]),
      );
    });
  }
}

// ─── Cart row — CHANGE 5: added price edit button ─────────────────────────────

class _CartRow extends StatelessWidget {
  final CartItem item;
  _CartRow({required this.item});

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<PosController>();
    final hasCustom = item.customPrice != null;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      child: Row(children: [
        Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
                color: C.card, borderRadius: BorderRadius.circular(8)),
            child: Center(
                child: Text(item.product.emoji,
                    style: const TextStyle(fontSize: 18)))),
        const SizedBox(width: 10),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(item.product.name,
                style: TextStyle(
                    color: C.text, fontSize: 12, fontWeight: FontWeight.w500),
                maxLines: 1,
                overflow: TextOverflow.ellipsis),
            // ── show strikethrough original + custom price if overridden ───
            // ── CHANGED: qtyWithUnit so "× 0.5 kg" not "× 0.5"
            Row(children: [
              if (hasCustom) ...[
                Text('Rs ${item.product.price.toStringAsFixed(0)}',
                    style: TextStyle(
                        color: C.textMuted,
                        fontSize: 10,
                        decoration: TextDecoration.lineThrough)),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                      'Rs ${item.customPrice!.toStringAsFixed(0)} × ${item.qtyWithUnit}',
                      style: const TextStyle(
                          color: AppColors.orange,
                          fontSize: 11,
                          fontWeight: FontWeight.w600)),
                ),
              ] else
                Text(
                    'Rs ${item.product.price.toStringAsFixed(0)} × ${item.qtyWithUnit}',
                    style: TextStyle(color: C.textSub, fontSize: 11)),
            ]),
          ]),
        ),
        // ── edit price button ─────────────────────────────────────────────
        GestureDetector(
          onTap: () => _showPriceDialog(context, ctrl),
          child: Container(
            width: 26,
            height: 26,
            margin: const EdgeInsets.only(right: 6),
            decoration: BoxDecoration(
              color: hasCustom ? AppColors.orange.withOpacity(0.12) : C.card,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                  color: hasCustom
                      ? AppColors.orange.withOpacity(0.5)
                      : C.cardBorder),
            ),
            child: Icon(Icons.edit_rounded,
                size: 13, color: hasCustom ? AppColors.orange : C.textSub),
          ),
        ),
        Row(children: [
          _qBtn(Icons.remove_rounded, AppColors.red,
              () => ctrl.decrementQty(item.product.id)),
          // ── CHANGED: tap the number to type an exact quantity
          GestureDetector(
            onTap: () =>
                ctrl.openNumpad('qty_${item.product.id}', item.quantity),
            child: SizedBox(
                width: 36,
                child: Text(item.qtyLabel,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: C.text,
                        fontSize: 13,
                        fontWeight: FontWeight.w700))),
          ),
          _qBtn(Icons.add_rounded, AppColors.green,
              () => ctrl.incrementQty(item.product.id)),
        ]),
        const SizedBox(width: 8),
        SizedBox(
            width: 62,
            child: Text('Rs ${item.subtotal.toStringAsFixed(0)}',
                textAlign: TextAlign.right,
                style: TextStyle(
                    color: C.text, fontSize: 12, fontWeight: FontWeight.w600))),
      ]),
    );
  }

  Widget _qBtn(IconData icon, Color color, VoidCallback onTap) =>
      GestureDetector(
        onTap: onTap,
        child: Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(6)),
            child: Icon(icon, size: 14, color: color)),
      );

  void _showPriceDialog(BuildContext context, PosController ctrl) {
    final hasCustom = item.customPrice != null;
    final priceCtrl = TextEditingController(
        text: hasCustom ? item.customPrice!.toStringAsFixed(0) : '');

    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          width: 300,
          decoration: BoxDecoration(
              color: C.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: C.cardBorder)),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 12, 12),
              decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: C.cardBorder))),
              child: Row(children: [
                const Icon(Icons.edit_rounded,
                    color: AppColors.orange, size: 16),
                const SizedBox(width: 8),
                Expanded(
                    child: Text('Price: ${item.product.name}',
                        style: TextStyle(
                            color: C.text,
                            fontSize: 14,
                            fontWeight: FontWeight.w700),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis)),
                GestureDetector(
                    onTap: () => Get.back(),
                    child:
                        Icon(Icons.close_rounded, color: C.textSub, size: 18)),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                      color: C.bg, borderRadius: BorderRadius.circular(8)),
                  child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // ── CHANGED: show "/ kg" for weighted items
                        Text(
                            'Original Price'
                            '${item.product.isWeighted ? ' / ${item.product.unit}' : ''}',
                            style: TextStyle(color: C.textSub, fontSize: 12)),
                        Text('Rs ${item.product.price.toStringAsFixed(0)}',
                            style: TextStyle(
                                color: C.textSub,
                                fontSize: 12,
                                fontWeight: FontWeight.w600)),
                      ]),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: priceCtrl,
                  autofocus: true,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[\d.]'))
                  ],
                  style: TextStyle(
                      color: C.text, fontSize: 18, fontWeight: FontWeight.w700),
                  decoration: InputDecoration(
                    hintText: item.product.price.toStringAsFixed(0),
                    hintStyle: TextStyle(color: C.textMuted, fontSize: 18),
                    prefixText: 'Rs  ',
                    prefixStyle: TextStyle(color: C.textSub, fontSize: 15),
                    filled: true,
                    fillColor: C.bg,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 14),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(
                            color: AppColors.orange, width: 1.5)),
                    enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: C.cardBorder)),
                    focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(
                            color: AppColors.orange, width: 1.5)),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                    'This price applies to this sale only.\nOriginal product price is not changed.',
                    style: TextStyle(color: C.textMuted, fontSize: 10),
                    textAlign: TextAlign.center),
                const SizedBox(height: 14),
                Row(children: [
                  if (hasCustom) ...[
                    Expanded(
                        child: GestureDetector(
                      onTap: () {
                        ctrl.setItemCustomPrice(item.product.id, null);
                        Get.back();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        margin: const EdgeInsets.only(right: 8),
                        decoration: BoxDecoration(
                            color: C.bg,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: C.cardBorder)),
                        child: Text('Reset',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                color: C.textSub,
                                fontSize: 13,
                                fontWeight: FontWeight.w600)),
                      ),
                    )),
                  ],
                  Expanded(
                      flex: 2,
                      child: GestureDetector(
                        onTap: () {
                          final val = double.tryParse(priceCtrl.text);
                          if (val != null && val > 0)
                            ctrl.setItemCustomPrice(item.product.id, val);
                          Get.back();
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          decoration: BoxDecoration(
                              color: AppColors.orange,
                              borderRadius: BorderRadius.circular(10)),
                          child: const Text('Apply Price',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700)),
                        ),
                      )),
                ]),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

// ─── Cart totals (unchanged) ──────────────────────────────────────────────────

class _CartTotals extends StatelessWidget {
  _CartTotals();
  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<PosController>();
    return Obx(() {
      // Read inside the Obx so these follow the cart and the Settings key.
      final costCode = PriceCodeService.instance.encode(ctrl.cartCost);
      final isAmt = ctrl.discountIsAmount.value;
      final dv = ctrl.globalDiscount.value;
      final discLabel = isAmt ? 'Rs ${fmtQty(dv)}' : '${fmtQty(dv)}%';
      return Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
          child: Column(children: [
            _row('Subtotal', 'Rs ${ctrl.subtotal.toStringAsFixed(0)}',
                C.textSub),
            if (ctrl.discountAmount > 0)
              _row(isAmt ? 'Discount' : 'Discount ($discLabel)',
                  '- Rs ${ctrl.discountAmount.toStringAsFixed(0)}',
                  AppColors.green),
            if (ctrl.taxEnabled.value)
              _row(
                  'GST (${ctrl.taxRate.value.toStringAsFixed(0)}%)',
                  '+ Rs ${ctrl.taxAmount.toStringAsFixed(0)}',
                  AppColors.orange),
            Divider(color: C.cardBorder, height: 14),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text('TOTAL',
                  style: TextStyle(
                      color: C.text,
                      fontSize: 14,
                      fontWeight: FontWeight.w700)),
              // Cost of everything in the cart, in the private price code
              // (no title).
              if (costCode.isNotEmpty)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                              color: AppColors.orange.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(6)),
                          child: Text(costCode,
                              style: const TextStyle(
                                  color: AppColors.orange,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 1)),
                        ),
                      ),
                    ),
                  ),
                )
              else
                const Spacer(),
              Text('Rs ${ctrl.total.toStringAsFixed(0)}',
                  style: const TextStyle(
                      color: AppColors.green,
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
                  child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.local_offer_rounded,
                            size: 13, color: C.textSub),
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
      final isEmpty = ctrl.cart.isEmpty;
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
                      label: 'Cash',
                      icon: '💵',
                      color: AppColors.green,
                      enabled: !isEmpty,
                      onTap: ctrl.startCashCheckout)),
              const SizedBox(width: 6),
              Expanded(
                  child: _CheckoutBtn(
                      label: 'Online',
                      icon: '📱',
                      color: AppColors.primary,
                      enabled: !isEmpty,
                      onTap: ctrl.startOnlineCheckout)),
              const SizedBox(width: 6),
              Expanded(
                  child: _CheckoutBtn(
                      label: 'Kata',
                      icon: '📒',
                      color: AppColors.orange,
                      enabled: !isEmpty,
                      onTap: ctrl.startKataCheckout)),
            ])),
          ]),
        ]),
      );
    });
  }
}

class _CheckoutBtn extends StatelessWidget {
  final String label;
  final String icon;
  final Color color;
  final bool enabled;
  final VoidCallback onTap;
  _CheckoutBtn(
      {required this.label,
      required this.icon,
      required this.color,
      required this.enabled,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          color: enabled ? color.withOpacity(0.15) : C.card,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
              color: enabled ? color.withOpacity(0.5) : C.cardBorder,
              width: enabled ? 1.5 : 1),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(icon, style: const TextStyle(fontSize: 18)),
          const SizedBox(height: 3),
          Text(label,
              style: TextStyle(
                  color: enabled ? color : C.textMuted,
                  fontSize: 11,
                  fontWeight: FontWeight.w700)),
        ]),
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
      if (!pay && !numpad && !customer && !receipt && !weight)
        return const SizedBox.shrink();
      Widget modal;
      if (weight)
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
          if (!receipt) {
            ctrl.showPaymentModal.value = false;
            ctrl.showNumpad.value = false;
            ctrl.showCustomerModal.value = false;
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
      final overStock = qty > p.stock;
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

class _PaymentModal extends StatelessWidget {
  _PaymentModal();

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<PosController>();
    return Obx(() {
      final type = ctrl.checkoutType.value;
      final total = ctrl.total;
      return Dialog(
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
                    _tapableAmount(
                        value: ctrl.cashReceived.value > 0
                            ? 'Rs ${ctrl.cashReceived.value.toStringAsFixed(0)}'
                            : 'Tap to enter',
                        hint: ctrl.cashReceived.value <= 0,
                        onTap: () =>
                            ctrl.openNumpad('cash', ctrl.cashReceived.value)),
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
                                        margin: const EdgeInsets.only(right: 6),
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
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                Text(ctrl.selectedCustomer.value!.name,
                                    style: TextStyle(
                                        color: C.text,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600)),
                                Text(
                                    'Current Kata: Rs ${ctrl.selectedCustomer.value!.kataBalance.toStringAsFixed(0)}',
                                    style: TextStyle(
                                        color: AppColors.orange, fontSize: 11)),
                              ])),
                        ]),
                      ),
                      const SizedBox(height: 14),
                    ],
                    _sectionLabel('Kata Amount (full or partial)'),
                    const SizedBox(height: 6),
                    _tapableAmount(
                        value: 'Rs ${ctrl.kataAmount.value.toStringAsFixed(0)}',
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
                ])),
          ]),
        ),
      );
    });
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

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<PosController>();
    return Dialog(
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
                  _receiptRow('Change', 'Rs ${sale.change.toStringAsFixed(0)}',
                      AppColors.green),
              ]),
            )),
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
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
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
        child: TextField(
          controller: c,
          focusNode: focus,
          autofocus: autofocus,
          keyboardType: type,
          textInputAction: action,
          onSubmitted: onSubmit,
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
      );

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
            onSubmit: (_) => ctrl.saveNewCustomer()),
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
              onPressed: ctrl.saveNewCustomer,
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

    return Dialog(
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
                                    : ctrl.numpadTarget.value.startsWith('qty_')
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
                    _discModeBtn(ctrl, '%', !ctrl.discountIsAmount.value, false),
                    const SizedBox(width: 8),
                    _discModeBtn(ctrl, 'Rs', ctrl.discountIsAmount.value, true),
                  ]),
                ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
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
            border:
                Border.all(color: on ? AppColors.primary : C.cardBorder),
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
