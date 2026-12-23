// lib/src/views/suppliers/supplier_orders_tab.dart
//
// Orders tab for the supplier detail panel, plus the supplier-comparison
// sheet used from the products screen.
//
// Nothing here writes to the DB directly — everything goes through
// SupplierController, which goes through PurchaseOrderDao.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:posora/db/purchase_order_dao.dart';

import 'package:posora/src/controllers/supplier_controller.dart';
import 'package:posora/src/models/supplier_models.dart';
import 'package:posora/src/models/purchase_order_models.dart';
import 'package:posora/db/database_helper.dart';
import 'package:posora/src/theme/ai_app_theme.dart';

String _fmt(double v) {
  if (v >= 1000) {
    return '${v ~/ 1000},${(v % 1000).toStringAsFixed(0).padLeft(3, '0')}';
  }
  return v.toStringAsFixed(0);
}

String _fmtQty(double v) {
  if (v == v.roundToDouble()) return v.toStringAsFixed(0);
  return v
      .toStringAsFixed(3)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');
}

// ═══════════════════════════════════════════════════════════════════════════════
//  ORDERS TAB
// ═══════════════════════════════════════════════════════════════════════════════

class SupplierOrdersTab extends StatefulWidget {
  final SupplierModel supplier;
  const SupplierOrdersTab({super.key, required this.supplier});

  @override
  State<SupplierOrdersTab> createState() => _SupplierOrdersTabState();
}

class _SupplierOrdersTabState extends State<SupplierOrdersTab> {
  final ctrl = Get.find<SupplierController>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _reload());
  }

  @override
  void didUpdateWidget(SupplierOrdersTab old) {
    super.didUpdateWidget(old);
    if (old.supplier.id != widget.supplier.id) _reload();
  }

  void _reload() => ctrl.loadOrders(supplierId: widget.supplier.id);

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // ── Toolbar: status filters + New Order ───────────────────────────
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
        child: Row(children: [
          Obx(() => Row(children: [
                _filterChip(null, 'All'),
                const SizedBox(width: 6),
                _filterChip(OrderStatus.pending, 'Pending'),
                const SizedBox(width: 6),
                _filterChip(OrderStatus.shipped, 'On the Way'),
                const SizedBox(width: 6),
                _filterChip(OrderStatus.received, 'Received'),
              ])),
          const Spacer(),
          GestureDetector(
            onTap: () async {
              await showCreateOrderDialog(context, widget.supplier);
              _reload();
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(8)),
              child: const Row(children: [
                Icon(Icons.add_rounded, color: Colors.white, size: 15),
                SizedBox(width: 6),
                Text('New Order',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600)),
              ]),
            ),
          ),
        ]),
      ),

      // ── Open-orders value strip ───────────────────────────────────────
      FutureBuilder<double>(
        future: ctrl.openOrdersValue(supplierId: widget.supplier.id),
        builder: (_, snap) {
          final v = snap.data ?? 0;
          if (v <= 0) return const SizedBox.shrink();
          return Container(
            margin: const EdgeInsets.fromLTRB(20, 0, 20, 10),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.orange.withOpacity(0.06),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.orange.withOpacity(0.2)),
            ),
            child: Row(children: [
              const Icon(Icons.local_shipping_rounded,
                  size: 14, color: AppColors.orange),
              const SizedBox(width: 8),
              Expanded(
                  child: Text('Value of goods still on order',
                      style: TextStyle(
                          color: C.textSub, fontSize: 12))),
              Text('Rs ${_fmt(v)}',
                  style: const TextStyle(
                      color: AppColors.orange,
                      fontSize: 14,
                      fontWeight: FontWeight.w800)),
            ]),
          );
        },
      ),

      // ── List ──────────────────────────────────────────────────────────
      Expanded(
        child: Obx(() {
          if (ctrl.ordersLoading.value) {
            return const Center(
                child: CircularProgressIndicator(color: AppColors.primary));
          }
          final list = ctrl.orders;
          if (list.isEmpty) {
            return Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('🚚', style: TextStyle(fontSize: 38)),
              const SizedBox(height: 10),
              Text('No orders yet',
                  style: TextStyle(
                      color: C.text,
                      fontSize: 14,
                      fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(
                  'Tap "New Order" to order stock from ${widget.supplier.name}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: C.textMuted, fontSize: 11)),
            ]));
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            itemCount: list.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (_, i) => _OrderCard(
              data: list[i],
              supplier: widget.supplier,
              onChanged: _reload,
            ),
          );
        }),
      ),
    ]);
  }

  Widget _filterChip(OrderStatus? status, String label) {
    final active = ctrl.orderFilter.value == status;
    return GestureDetector(
      onTap: () {
        ctrl.orderFilter.value = status;
        _reload();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: active
              ? (status?.color ?? AppColors.primary).withOpacity(0.15)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
              color: active
                  ? (status?.color ?? AppColors.primary)
                  : C.cardBorder),
        ),
        child: Text(label,
            style: TextStyle(
                color: active
                    ? (status?.color ?? AppColors.primary)
                    : C.textMuted,
                fontSize: 11,
                fontWeight: active ? FontWeight.w600 : FontWeight.w400)),
      ),
    );
  }
}

// ─── Order card ───────────────────────────────────────────────────────────────

class _OrderCard extends StatefulWidget {
  final PurchaseOrderWithItems data;
  final SupplierModel supplier;
  final VoidCallback onChanged;
  const _OrderCard(
      {required this.data, required this.supplier, required this.onChanged});

  @override
  State<_OrderCard> createState() => _OrderCardState();
}

class _OrderCardState extends State<_OrderCard> {
  bool _expanded = false;

  PurchaseOrderModel get o => widget.data.order;
  List<PurchaseOrderItemModel> get items => widget.data.items;

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<SupplierController>();
    final st = o.status;

    return Container(
      decoration: BoxDecoration(
        color: C.card,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
            color: o.isLate
                ? AppColors.red.withOpacity(0.4)
                : st.color.withOpacity(0.25)),
      ),
      child: Column(children: [
        // ── Header row ────────────────────────────────────────────────
        GestureDetector(
          onTap: () => setState(() => _expanded = !_expanded),
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                    color: st.color.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(9)),
                child: Icon(st.icon, size: 18, color: st.color),
              ),
              const SizedBox(width: 12),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Row(children: [
                      Text(o.orderNo,
                          style: TextStyle(
                              color: C.text,
                              fontSize: 13,
                              fontWeight: FontWeight.w700)),
                      const SizedBox(width: 7),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                            color: st.color.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(4)),
                        child: Text('${st.emoji} ${st.label}',
                            style: TextStyle(
                                color: st.color,
                                fontSize: 9,
                                fontWeight: FontWeight.w700)),
                      ),
                      if (widget.data.hasShortages &&
                          st == OrderStatus.received) ...[
                        const SizedBox(width: 5),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                              color: AppColors.orange.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(4)),
                          child: const Text('Partial',
                              style: TextStyle(
                                  color: AppColors.orange,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w700)),
                        ),
                      ],
                    ]),
                    const SizedBox(height: 3),
                    Text(
                        '${widget.data.itemCount} item'
                        '${widget.data.itemCount == 1 ? '' : 's'}  ·  '
                        '${o.createdLabel}',
                        style: TextStyle(
                            color: C.textSub, fontSize: 11)),
                    const SizedBox(height: 2),
                    Text(o.dueLabel,
                        style: TextStyle(
                            color: o.dueColor,
                            fontSize: 10,
                            fontWeight: FontWeight.w600)),
                  ])),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text('Rs ${_fmt(o.total)}',
                    style: TextStyle(
                        color: C.text,
                        fontSize: 14,
                        fontWeight: FontWeight.w700)),
                if (st == OrderStatus.received &&
                    widget.data.receivedTotal != o.total)
                  Text('billed Rs ${_fmt(widget.data.receivedTotal)}',
                      style: TextStyle(
                          color: C.textMuted, fontSize: 9)),
              ]),
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: AnimatedRotation(
                  turns: _expanded ? 0.5 : 0,
                  duration: const Duration(milliseconds: 180),
                  child: Icon(Icons.keyboard_arrow_down_rounded,
                      size: 18, color: C.textMuted),
                ),
              ),
            ]),
          ),
        ),

        // ── Collapsed summary line ────────────────────────────────────
        if (!_expanded)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            child: Row(children: [
              Icon(Icons.inventory_2_rounded,
                  size: 11, color: C.textMuted),
              const SizedBox(width: 6),
              Expanded(
                  child: Text(widget.data.itemsSummary,
                      style: TextStyle(
                          color: C.textMuted, fontSize: 10),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis)),
            ]),
          ),

        // ── Expanded: item table ──────────────────────────────────────
        if (_expanded) ...[
          Divider(color: C.cardBorder.withOpacity(0.5), height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            child: Column(children: [
              Row(children: [
                Expanded(
                    flex: 5,
                    child: Text('Item',
                        style: TextStyle(
                            color: C.textMuted,
                            fontSize: 9,
                            fontWeight: FontWeight.w600))),
                SizedBox(
                    width: 60,
                    child: Text('Ordered',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                            color: C.textMuted,
                            fontSize: 9,
                            fontWeight: FontWeight.w600))),
                SizedBox(
                    width: 60,
                    child: Text('Got',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                            color: C.textMuted,
                            fontSize: 9,
                            fontWeight: FontWeight.w600))),
                SizedBox(
                    width: 62,
                    child: Text('Cost',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                            color: C.textMuted,
                            fontSize: 9,
                            fontWeight: FontWeight.w600))),
                SizedBox(
                    width: 66,
                    child: Text('Amount',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                            color: C.textMuted,
                            fontSize: 9,
                            fontWeight: FontWeight.w600))),
              ]),
              const SizedBox(height: 6),
              ...items.map((it) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(children: [
                      Expanded(
                          flex: 5,
                          child: Text(it.productName,
                              style: TextStyle(
                                  color: C.text, fontSize: 11.5),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis)),
                      SizedBox(
                          width: 60,
                          child: Text('${it.qtyLabel} ${it.unit}',
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                  color: C.textSub,
                                  fontSize: 11.5))),
                      SizedBox(
                          width: 60,
                          child: Text(
                              o.status == OrderStatus.received
                                  ? it.receivedQtyLabel
                                  : '—',
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                  color: it.isShort &&
                                          o.status == OrderStatus.received
                                      ? AppColors.orange
                                      : C.textSub,
                                  fontSize: 11.5,
                                  fontWeight: it.isShort
                                      ? FontWeight.w600
                                      : FontWeight.w400))),
                      SizedBox(
                          width: 62,
                          child: Text('Rs ${_fmt(it.costPrice)}',
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                  color: C.textSub,
                                  fontSize: 11.5))),
                      SizedBox(
                          width: 66,
                          child: Text('Rs ${_fmt(it.subtotal)}',
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                  color: C.text,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600))),
                    ]),
                  )),
              if (o.note.isNotEmpty) ...[
                const SizedBox(height: 8),
                Row(children: [
                  Icon(Icons.notes_rounded,
                      size: 11, color: C.textMuted),
                  const SizedBox(width: 6),
                  Expanded(
                      child: Text(o.note,
                          style: TextStyle(
                              color: C.textSub, fontSize: 11))),
                ]),
              ],
            ]),
          ),

          // ── Actions ─────────────────────────────────────────────────
          if (st.nextOptions.isNotEmpty) ...[
            Divider(color: C.cardBorder.withOpacity(0.5), height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              child: Row(children: [
                if (st == OrderStatus.pending)
                  _actionBtn(
                    label: 'Mark On the Way',
                    icon: Icons.local_shipping_rounded,
                    color: AppColors.primary,
                    onTap: () async {
                      await ctrl.setOrderStatus(o.id, OrderStatus.shipped,
                          supplierId: widget.supplier.id);
                      widget.onChanged();
                    },
                  ),
                if (st.isOpen) ...[
                  const SizedBox(width: 8),
                  _actionBtn(
                    label: 'Receive',
                    icon: Icons.inventory_rounded,
                    color: AppColors.green,
                    filled: true,
                    onTap: () async {
                      await showReceiveDialog(
                          context, widget.data, widget.supplier);
                      widget.onChanged();
                    },
                  ),
                ],
                const Spacer(),
                if (st.isOpen)
                  GestureDetector(
                    onTap: () async {
                      await ctrl.setOrderStatus(o.id, OrderStatus.cancelled,
                          supplierId: widget.supplier.id);
                      widget.onChanged();
                    },
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                      child: Text('Cancel',
                          style: TextStyle(
                              color: AppColors.red,
                              fontSize: 11,
                              fontWeight: FontWeight.w600)),
                    ),
                  ),
              ]),
            ),
          ],
        ],
      ]),
    );
  }

  Widget _actionBtn({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
    bool filled = false,
  }) =>
      GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: filled ? color : color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: filled ? color : color.withOpacity(0.35)),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 13, color: filled ? Colors.white : color),
            const SizedBox(width: 6),
            Text(label,
                style: TextStyle(
                    color: filled ? Colors.white : color,
                    fontSize: 11,
                    fontWeight: FontWeight.w600)),
          ]),
        ),
      );
}

// ═══════════════════════════════════════════════════════════════════════════════
//  CREATE ORDER DIALOG
// ═══════════════════════════════════════════════════════════════════════════════

class _DraftItem {
  final Map<String, dynamic> product;
  final TextEditingController qtyCtrl;
  final TextEditingController costCtrl;

  _DraftItem({required this.product, double? cost})
      : qtyCtrl = TextEditingController(text: '1'),
        costCtrl = TextEditingController(
            text: (cost ?? 0) > 0 ? cost!.toStringAsFixed(0) : '');

  String get id => product['id'] as String;
  String get name => product['name'] as String;
  String get unit => product['unit'] as String? ?? 'pcs';
  double get qty => double.tryParse(qtyCtrl.text) ?? 0;
  double get cost => double.tryParse(costCtrl.text) ?? 0;
  double get subtotal => qty * cost;

  void dispose() {
    qtyCtrl.dispose();
    costCtrl.dispose();
  }
}

Future<void> showCreateOrderDialog(
    BuildContext context, SupplierModel supplier) async {
  final ctrl = Get.find<SupplierController>();
  final linked = await ctrl.getProductsForSupplier(supplier.id);
  if (!context.mounted) return;
  await showDialog(
    context: context,
    builder: (_) => _CreateOrderDialog(supplier: supplier, linked: linked),
  );
}

class _CreateOrderDialog extends StatefulWidget {
  final SupplierModel supplier;
  final List<Map<String, dynamic>> linked;
  const _CreateOrderDialog({required this.supplier, required this.linked});

  @override
  State<_CreateOrderDialog> createState() => _CreateOrderDialogState();
}

class _CreateOrderDialogState extends State<_CreateOrderDialog> {
  final ctrl = Get.find<SupplierController>();
  final noteCtrl = TextEditingController();
  final draft = <_DraftItem>[];
  DateTime? _expected;
  bool _saving = false;

  @override
  void dispose() {
    noteCtrl.dispose();
    for (final d in draft) d.dispose();
    super.dispose();
  }

  double get total => draft.fold(0.0, (s, i) => s + i.subtotal);

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _expected ?? DateTime.now().add(const Duration(days: 3)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (_, child) => Theme(
        data: ThemeData.dark().copyWith(
            colorScheme: const ColorScheme.dark(primary: AppColors.primary)),
        child: child!,
      ),
    );
    if (picked != null) setState(() => _expected = picked);
  }

  Future<void> _submit() async {
    final valid = draft.where((d) => d.qty > 0 && d.cost > 0).toList();
    if (valid.isEmpty) {
      Get.snackbar('Nothing to order', 'Add a product with qty and cost',
          backgroundColor: C.card, colorText: AppColors.red);
      return;
    }
    setState(() => _saving = true);

    // orderId is stamped by the controller — placeholder here
    final items = valid
        .map((d) => PurchaseOrderItemModel(
              id: '',
              orderId: '',
              productId: d.id,
              productName: d.name,
              unit: d.unit,
              qty: d.qty,
              costPrice: d.cost,
              subtotal: d.subtotal,
            ))
        .toList();

    await ctrl.createOrder(
      supplierId: widget.supplier.id,
      items: items,
      expectedAt: _expected,
      note: noteCtrl.text.trim(),
    );
    if (mounted) Navigator.of(context).pop();
  }

  void _addProduct() {
    showModalBottomSheet(
      context: context,
      backgroundColor: C.card,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (_) => Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          margin: const EdgeInsets.only(top: 10),
          width: 40,
          height: 4,
          decoration: BoxDecoration(
              color: C.cardBorder,
              borderRadius: BorderRadius.circular(2)),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(20, 14, 20, 10),
          child: Align(
              alignment: Alignment.centerLeft,
              child: Text('Add Product to Order',
                  style: TextStyle(
                      color: C.text,
                      fontSize: 14,
                      fontWeight: FontWeight.w700))),
        ),
        Divider(color: C.cardBorder, height: 1),
        ConstrainedBox(
          constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.4),
          child: widget.linked.isEmpty
              ? Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                      'No products linked to this supplier yet.\n'
                      'Link products in the Products tab first.',
                      textAlign: TextAlign.center,
                      style:
                          TextStyle(color: C.textMuted, fontSize: 12)),
                )
              : ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemCount: widget.linked.length,
                  separatorBuilder: (_, __) =>
                      Divider(color: C.cardBorder, height: 1),
                  itemBuilder: (_, i) {
                    final p = widget.linked[i];
                    final already = draft.any((d) => d.id == p['id']);
                    final stock = (p['stock'] as num? ?? 0).toDouble();
                    final low = (p['low_stock_alert'] as num? ?? 0).toDouble();
                    final isLow = stock <= low;
                    return GestureDetector(
                      onTap: already
                          ? null
                          : () {
                              setState(() => draft.add(_DraftItem(
                                  product: p,
                                  cost: (p['supplier_cost'] as num? ?? 0)
                                      .toDouble())));
                              Navigator.pop(context);
                            },
                      child: Opacity(
                        opacity: already ? 0.4 : 1,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 20, vertical: 12),
                          child: Row(children: [
                            Text(p['emoji'] as String? ?? '📦',
                                style: const TextStyle(fontSize: 22)),
                            const SizedBox(width: 12),
                            Expanded(
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                  Text(p['name'] as String,
                                      style: TextStyle(
                                          color: C.text,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w500)),
                                  Row(children: [
                                    Text(
                                        'Stock: ${_fmtQty(stock)} ${p['unit'] ?? 'pcs'}',
                                        style: TextStyle(
                                            color: isLow
                                                ? AppColors.orange
                                                : C.textSub,
                                            fontSize: 11)),
                                    if (isLow) ...[
                                      const SizedBox(width: 6),
                                      const Text('LOW',
                                          style: TextStyle(
                                              color: AppColors.orange,
                                              fontSize: 9,
                                              fontWeight: FontWeight.w700)),
                                    ],
                                  ]),
                                ])),
                            if (already)
                              const Text('Added ✓',
                                  style: TextStyle(
                                      color: AppColors.green, fontSize: 11)),
                          ]),
                        ),
                      ),
                    );
                  },
                ),
        ),
        const SizedBox(height: 16),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        width: 540,
        constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.88),
        decoration: BoxDecoration(
            color: C.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: C.cardBorder)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          // Header
          Container(
            padding: const EdgeInsets.fromLTRB(20, 18, 16, 16),
            decoration: BoxDecoration(
                border:
                    Border(bottom: BorderSide(color: C.cardBorder))),
            child: Row(children: [
              Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                      color: AppColors.primary.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(10)),
                  child: const Icon(Icons.add_shopping_cart_rounded,
                      color: AppColors.primary, size: 18)),
              const SizedBox(width: 10),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text('New Order',
                        style: TextStyle(
                            color: C.text,
                            fontSize: 15,
                            fontWeight: FontWeight.w700)),
                    Text(widget.supplier.name,
                        style: TextStyle(
                            color: C.textSub, fontSize: 12)),
                  ])),
              GestureDetector(
                  onTap: () => Navigator.of(context).pop(),
                  child: Icon(Icons.close_rounded,
                      color: C.textSub, size: 20)),
            ]),
          ),

          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Text('Items',
                          style: TextStyle(
                              color: C.textSub,
                              fontSize: 11,
                              fontWeight: FontWeight.w600)),
                      const Spacer(),
                      GestureDetector(
                        onTap: _addProduct,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                              color: AppColors.primary.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                  color: AppColors.primary.withOpacity(0.3))),
                          child: const Row(children: [
                            Icon(Icons.add_rounded,
                                color: AppColors.primary, size: 13),
                            SizedBox(width: 4),
                            Text('Add Product',
                                style: TextStyle(
                                    color: AppColors.primary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600)),
                          ]),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 8),

                    if (draft.isEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 20),
                        decoration: BoxDecoration(
                            color: C.bg,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: C.cardBorder)),
                        child: Center(
                            child: Text('Tap "Add Product" to build the order',
                                style: TextStyle(
                                    color: C.textMuted, fontSize: 12))),
                      )
                    else ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        child: Row(children: [
                          Expanded(
                              flex: 4,
                              child: Text('Product',
                                  style: TextStyle(
                                      color: C.textSub,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600))),
                          SizedBox(width: 8),
                          SizedBox(
                              width: 78,
                              child: Text('Qty',
                                  style: TextStyle(
                                      color: C.textSub,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600))),
                          SizedBox(width: 8),
                          SizedBox(
                              width: 84,
                              child: Text('Cost/unit',
                                  style: TextStyle(
                                      color: C.textSub,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600))),
                          SizedBox(width: 8),
                          SizedBox(
                              width: 70,
                              child: Text('Subtotal',
                                  style: TextStyle(
                                      color: C.textSub,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600))),
                          SizedBox(width: 24),
                        ]),
                      ),
                      ...draft.map((d) => Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 8),
                              decoration: BoxDecoration(
                                  color: C.bg,
                                  borderRadius: BorderRadius.circular(8),
                                  border:
                                      Border.all(color: C.cardBorder)),
                              child: Row(children: [
                                Expanded(
                                    flex: 4,
                                    child: Text(d.name,
                                        style: TextStyle(
                                            color: C.text,
                                            fontSize: 12),
                                        overflow: TextOverflow.ellipsis)),
                                const SizedBox(width: 8),
                                SizedBox(
                                    width: 78,
                                    child: _miniField(d.qtyCtrl,
                                        suffix: d.unit,
                                        onChanged: () => setState(() {}))),
                                const SizedBox(width: 8),
                                SizedBox(
                                    width: 84,
                                    child: _miniField(d.costCtrl,
                                        prefix: 'Rs ',
                                        onChanged: () => setState(() {}))),
                                const SizedBox(width: 8),
                                SizedBox(
                                    width: 70,
                                    child: Text('Rs ${_fmt(d.subtotal)}',
                                        style: const TextStyle(
                                            color: AppColors.green,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600))),
                                GestureDetector(
                                  onTap: () {
                                    setState(() => draft.remove(d));
                                    d.dispose();
                                  },
                                  child: const Icon(Icons.close_rounded,
                                      size: 16, color: AppColors.red),
                                ),
                              ]),
                            ),
                          )),
                      Container(
                        margin: const EdgeInsets.only(top: 4),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 9),
                        decoration: BoxDecoration(
                            color: AppColors.primary.withOpacity(0.06),
                            borderRadius: BorderRadius.circular(8)),
                        child: Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Text('Order Total: ',
                                  style: TextStyle(
                                      color: C.textSub,
                                      fontSize: 12)),
                              Text('Rs ${_fmt(total)}',
                                  style: const TextStyle(
                                      color: AppColors.primary,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800)),
                            ]),
                      ),
                    ],
                    const SizedBox(height: 16),

                    // Expected date
                    Text('Expected Delivery',
                        style: TextStyle(
                            color: C.textSub,
                            fontSize: 11,
                            fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    GestureDetector(
                      onTap: _pickDate,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                            color: C.bg,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                                color: _expected != null
                                    ? AppColors.primary.withOpacity(0.5)
                                    : C.cardBorder)),
                        child: Row(children: [
                          Icon(Icons.calendar_month_rounded,
                              size: 15,
                              color: _expected != null
                                  ? AppColors.primary
                                  : C.textSub),
                          const SizedBox(width: 10),
                          Expanded(
                              child: Text(
                                  _expected == null
                                      ? 'No date set (optional)'
                                      : PurchaseOrderModel.fmtDate(_expected!),
                                  style: TextStyle(
                                      color: _expected != null
                                          ? C.text
                                          : C.textMuted,
                                      fontSize: 13))),
                          if (_expected != null)
                            GestureDetector(
                              onTap: () => setState(() => _expected = null),
                              child: Icon(Icons.close_rounded,
                                  size: 15, color: C.textSub),
                            ),
                        ]),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Note
                    Text('Note (optional)',
                        style: TextStyle(
                            color: C.textSub,
                            fontSize: 11,
                            fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: noteCtrl,
                      style: TextStyle(
                          color: C.text, fontSize: 13),
                      decoration: InputDecoration(
                        hintText: 'e.g. Deliver before Friday',
                        hintStyle: TextStyle(
                            color: C.textMuted, fontSize: 13),
                        filled: true,
                        fillColor: C.bg,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide:
                                BorderSide(color: C.cardBorder)),
                        enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide:
                                BorderSide(color: C.cardBorder)),
                        focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: const BorderSide(
                                color: AppColors.primary, width: 1.5)),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                          color: AppColors.orange.withOpacity(0.06),
                          borderRadius: BorderRadius.circular(7)),
                      child: Row(children: [
                        Icon(Icons.info_outline_rounded,
                            size: 13, color: AppColors.orange),
                        SizedBox(width: 7),
                        Expanded(
                            child: Text(
                                'Stock and supplier balance are only updated when '
                                'you mark this order as received.',
                                style: TextStyle(
                                    color: C.textSub,
                                    fontSize: 11))),
                      ]),
                    ),
                  ]),
            ),
          ),

          // Footer
          Container(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            decoration: BoxDecoration(
                border: Border(top: BorderSide(color: C.cardBorder))),
            child: GestureDetector(
              onTap: _saving ? null : _submit,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 13),
                decoration: BoxDecoration(
                    color: (draft.isNotEmpty && !_saving)
                        ? AppColors.primary
                        : C.bg,
                    borderRadius: BorderRadius.circular(10)),
                child:
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(Icons.check_rounded,
                      color: (draft.isNotEmpty && !_saving)
                          ? Colors.white
                          : C.textMuted,
                      size: 16),
                  const SizedBox(width: 8),
                  Text(_saving ? 'Placing…' : 'Place Order',
                      style: TextStyle(
                          color: (draft.isNotEmpty && !_saving)
                              ? Colors.white
                              : C.textMuted,
                          fontSize: 14,
                          fontWeight: FontWeight.w700)),
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

Widget _miniField(TextEditingController c,
        {String? prefix, String? suffix, VoidCallback? onChanged}) =>
    TextField(
      controller: c,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[\d.]'))],
      onChanged: (_) => onChanged?.call(),
      style: TextStyle(color: C.text, fontSize: 12),
      decoration: InputDecoration(
        prefixText: prefix,
        prefixStyle: TextStyle(color: C.textMuted, fontSize: 10),
        suffixText: suffix,
        suffixStyle: TextStyle(color: C.textMuted, fontSize: 10),
        filled: true,
        fillColor: C.card,
        contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide: BorderSide(color: C.cardBorder)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide: BorderSide(color: C.cardBorder)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide: const BorderSide(color: AppColors.primary, width: 1.5)),
      ),
    );

// ═══════════════════════════════════════════════════════════════════════════════
//  RECEIVE ORDER DIALOG — supports partial delivery
// ═══════════════════════════════════════════════════════════════════════════════
//
// NEW — this dialog was never written in the previous chat (it was cut off
// right after the create-order dialog). Written to match the same style and
// wired to the receiveOrder() controller method you already have.

Future<void> showReceiveDialog(BuildContext context,
    PurchaseOrderWithItems data, SupplierModel supplier) async {
  await showDialog(
    context: context,
    builder: (_) => _ReceiveDialog(data: data, supplier: supplier),
  );
}

class _ReceiveDialog extends StatefulWidget {
  final PurchaseOrderWithItems data;
  final SupplierModel supplier;
  const _ReceiveDialog({required this.data, required this.supplier});

  @override
  State<_ReceiveDialog> createState() => _ReceiveDialogState();
}

class _ReceiveDialogState extends State<_ReceiveDialog> {
  late final Map<String, TextEditingController> _ctrls;
  bool _saving = false;

  // ── Pay Now ──────────────────────────────────────────────────────────────
  bool _payNow = false;
  bool _payAmountEdited = false; // true once the user types over the default
  late final TextEditingController _payAmountCtrl;
  final _refCtrl = TextEditingController();
  String _paymentMethod = 'Cash';

  static const _methods = [
    'Cash',
    'EasyPaisa',
    'JazzCash',
    'Card',
    'Bank Transfer',
    'Online'
  ];

  @override
  void initState() {
    super.initState();
    _ctrls = {
      for (final it in widget.data.items)
        it.id: TextEditingController(text: it.qtyLabel),
    };
    _payAmountCtrl = TextEditingController(text: _billed().toStringAsFixed(0));
  }

  @override
  void dispose() {
    for (final c in _ctrls.values) c.dispose();
    _payAmountCtrl.dispose();
    _refCtrl.dispose();
    super.dispose();
  }

  double _billed() {
    double total = 0;
    for (final it in widget.data.items) {
      final got = double.tryParse(_ctrls[it.id]!.text) ?? 0;
      total += got * it.costPrice;
    }
    return total;
  }

  double get _payAmount => double.tryParse(_payAmountCtrl.text) ?? 0;

  /// Keeps the pay-amount field tracking the billed total, unless the user
  /// has manually typed a different (partial) amount.
  void _syncPayAmount() {
    if (_payNow && !_payAmountEdited) {
      _payAmountCtrl.text = _billed().toStringAsFixed(0);
    }
  }

  String _remainingLabel() {
    final remaining = _billed() - _payAmount;
    if (remaining <= 0) {
      return 'Fully paid — nothing added to the supplier balance.';
    }
    return 'Rs ${_fmt(remaining)} stays on the supplier balance.';
  }

  Future<void> _confirm() async {
    setState(() => _saving = true);
    final ctrl = Get.find<SupplierController>();
    final receivedQtys = <String, double>{
      for (final it in widget.data.items)
        it.id: double.tryParse(_ctrls[it.id]!.text) ?? 0,
    };

    // 1. Receive — stock goes up, supplier is billed the full received amount.
    await ctrl.receiveOrder(widget.data.order.id,
        receivedQtys: receivedQtys, supplierId: widget.supplier.id);

    // 2. Optional — pay some or all of it back down right away.
    if (_payNow && _payAmount > 0) {
      await ctrl.recordPayment(
        supplierId: widget.supplier.id,
        amount: _payAmount,
        paymentMethod: _paymentMethod,
        reference: _refCtrl.text.trim(),
        note: 'Payment on receiving ${widget.data.order.orderNo}',
      );
    }

    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.data.order;
    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        width: 480,
        constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.85),
        decoration: BoxDecoration(
            color: C.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: C.cardBorder)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          // Header
          Container(
            padding: const EdgeInsets.fromLTRB(20, 18, 16, 16),
            decoration: BoxDecoration(
                border:
                    Border(bottom: BorderSide(color: C.cardBorder))),
            child: Row(children: [
              Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                      color: AppColors.green.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(10)),
                  child: const Icon(Icons.inventory_rounded,
                      color: AppColors.green, size: 18)),
              const SizedBox(width: 10),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text('Receive Order',
                        style: TextStyle(
                            color: C.text,
                            fontSize: 15,
                            fontWeight: FontWeight.w700)),
                    Text('${o.orderNo} · ${widget.supplier.name}',
                        style: TextStyle(
                            color: C.textSub, fontSize: 12)),
                  ])),
              GestureDetector(
                  onTap: () => Navigator.of(context).pop(),
                  child: Icon(Icons.close_rounded,
                      color: C.textSub, size: 20)),
            ]),
          ),

          // Info strip
          Container(
            margin: const EdgeInsets.fromLTRB(20, 14, 20, 0),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.06),
                borderRadius: BorderRadius.circular(8)),
            child: Row(children: [
              Icon(Icons.info_outline_rounded,
                  size: 13, color: AppColors.primary),
              SizedBox(width: 7),
              Expanded(
                  child: Text(
                      "Adjust quantity if less arrived than ordered — you're "
                      'only billed and stocked for what actually came in.',
                      style: TextStyle(
                          color: C.textSub, fontSize: 11))),
            ]),
          ),

          // Items
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
              child: Column(children: [
                Row(children: [
                  Expanded(
                      flex: 4,
                      child: Text('Item',
                          style: TextStyle(
                              color: C.textSub,
                              fontSize: 10,
                              fontWeight: FontWeight.w600))),
                  SizedBox(
                      width: 70,
                      child: Text('Ordered',
                          textAlign: TextAlign.right,
                          style: TextStyle(
                              color: C.textSub,
                              fontSize: 10,
                              fontWeight: FontWeight.w600))),
                  SizedBox(width: 8),
                  SizedBox(
                      width: 90,
                      child: Text('Received',
                          textAlign: TextAlign.right,
                          style: TextStyle(
                              color: C.textSub,
                              fontSize: 10,
                              fontWeight: FontWeight.w600))),
                ]),
                const SizedBox(height: 8),
                ...widget.data.items.map((it) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(children: [
                        Expanded(
                            flex: 4,
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(it.productName,
                                      style: TextStyle(
                                          color: C.text,
                                          fontSize: 12.5),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis),
                                  Text('Rs ${_fmt(it.costPrice)} / ${it.unit}',
                                      style: TextStyle(
                                          color: C.textMuted,
                                          fontSize: 10)),
                                ])),
                        SizedBox(
                            width: 70,
                            child: Text('${it.qtyLabel} ${it.unit}',
                                textAlign: TextAlign.right,
                                style: TextStyle(
                                    color: C.textSub,
                                    fontSize: 12))),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 90,
                          child: TextField(
                            controller: _ctrls[it.id],
                            textAlign: TextAlign.right,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                  RegExp(r'[\d.]'))
                            ],
                            onChanged: (_) => setState(_syncPayAmount),
                            style: TextStyle(
                                color: C.text, fontSize: 12),
                            decoration: InputDecoration(
                              suffixText: it.unit,
                              suffixStyle: TextStyle(
                                  color: C.textMuted, fontSize: 10),
                              filled: true,
                              fillColor: C.bg,
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 8),
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(6),
                                  borderSide: BorderSide(
                                      color: C.cardBorder)),
                              enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(6),
                                  borderSide: BorderSide(
                                      color: C.cardBorder)),
                              focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(6),
                                  borderSide: const BorderSide(
                                      color: AppColors.green, width: 1.5)),
                            ),
                          ),
                        ),
                      ]),
                    )),
                Container(
                  margin: const EdgeInsets.only(top: 6),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                  decoration: BoxDecoration(
                      color: AppColors.green.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(8)),
                  child:
                      Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                    Text('Will Bill: ',
                        style: TextStyle(
                            color: C.textSub, fontSize: 12)),
                    Text('Rs ${_fmt(_billed())}',
                        style: const TextStyle(
                            color: AppColors.green,
                            fontSize: 15,
                            fontWeight: FontWeight.w800)),
                  ]),
                ),

                // ── Pay Now ─────────────────────────────────────────────
                const SizedBox(height: 14),
                GestureDetector(
                  onTap: () => setState(() {
                    _payNow = !_payNow;
                    if (_payNow) _syncPayAmount();
                  }),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                        color: _payNow
                            ? AppColors.green.withOpacity(0.08)
                            : C.bg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                            color: _payNow
                                ? AppColors.green.withOpacity(0.4)
                                : C.cardBorder)),
                    child: Row(children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        width: 18,
                        height: 18,
                        decoration: BoxDecoration(
                          color: _payNow ? AppColors.green : Colors.transparent,
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(
                              color: _payNow
                                  ? AppColors.green
                                  : C.cardBorder,
                              width: 1.5),
                        ),
                        child: _payNow
                            ? const Icon(Icons.check_rounded,
                                size: 13, color: Colors.white)
                            : null,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                          child: Text('Pay supplier now',
                              style: TextStyle(
                                  color: C.text,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600))),
                      Icon(Icons.payments_rounded,
                          size: 15,
                          color:
                              _payNow ? AppColors.green : C.textMuted),
                    ]),
                  ),
                ),

                if (_payNow) ...[
                  const SizedBox(height: 10),
                  Row(children: [
                    Text('Amount',
                        style: TextStyle(
                            color: C.textSub,
                            fontSize: 11,
                            fontWeight: FontWeight.w600)),
                    const Spacer(),
                    GestureDetector(
                      onTap: () => setState(() {
                        _payAmountEdited = false;
                        _syncPayAmount();
                      }),
                      child: const Text('Full amount',
                          style: TextStyle(
                              color: AppColors.primary,
                              fontSize: 10,
                              fontWeight: FontWeight.w600)),
                    ),
                  ]),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _payAmountCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[\d.]'))
                    ],
                    onChanged: (_) => setState(() => _payAmountEdited = true),
                    style: TextStyle(
                        color: C.text,
                        fontSize: 14,
                        fontWeight: FontWeight.w600),
                    decoration: InputDecoration(
                      prefixText: 'Rs ',
                      prefixStyle: TextStyle(
                          color: C.textMuted, fontSize: 13),
                      filled: true,
                      fillColor: C.bg,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide:
                              BorderSide(color: C.cardBorder)),
                      enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide:
                              BorderSide(color: C.cardBorder)),
                      focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                              color: AppColors.green, width: 1.5)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text('Payment Method',
                      style: TextStyle(
                          color: C.textSub,
                          fontSize: 11,
                          fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: _methods.map((m) {
                      final active = _paymentMethod == m;
                      return GestureDetector(
                        onTap: () => setState(() => _paymentMethod = m),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: active
                                ? AppColors.green.withOpacity(0.15)
                                : C.bg,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                                color: active
                                    ? AppColors.green
                                    : C.cardBorder),
                          ),
                          child: Text(m,
                              style: TextStyle(
                                  color: active
                                      ? AppColors.green
                                      : C.textSub,
                                  fontSize: 11,
                                  fontWeight: active
                                      ? FontWeight.w600
                                      : FontWeight.w400)),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _refCtrl,
                    style: TextStyle(
                        color: C.text, fontSize: 13),
                    decoration: InputDecoration(
                      hintText: 'Reference (optional) — txn ID, cheque no.',
                      hintStyle: TextStyle(
                          color: C.textMuted, fontSize: 12),
                      filled: true,
                      fillColor: C.bg,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide:
                              BorderSide(color: C.cardBorder)),
                      enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide:
                              BorderSide(color: C.cardBorder)),
                      focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                              color: AppColors.green, width: 1.5)),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(children: [
                    Icon(Icons.info_outline_rounded,
                        size: 12, color: C.textMuted),
                    const SizedBox(width: 6),
                    Expanded(
                        child: Text(_remainingLabel(),
                            style: TextStyle(
                                color: C.textMuted, fontSize: 10.5))),
                  ]),
                ],
              ]),
            ),
          ),

          // Footer
          Container(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            decoration: BoxDecoration(
                border: Border(top: BorderSide(color: C.cardBorder))),
            child: GestureDetector(
              onTap: _saving ? null : _confirm,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 13),
                decoration: BoxDecoration(
                    color: _saving ? C.bg : AppColors.green,
                    borderRadius: BorderRadius.circular(10)),
                child:
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(Icons.check_circle_rounded,
                      color: _saving ? C.textMuted : Colors.white,
                      size: 16),
                  const SizedBox(width: 8),
                  Text(
                      _saving
                          ? 'Receiving…'
                          : (_payNow && _payAmount > 0)
                              ? 'Receive & Pay Rs ${_fmt(_payAmount)}'
                              : 'Confirm Received',
                      style: TextStyle(
                          color: _saving ? C.textMuted : Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w700)),
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  SUPPLIER COMPARISON SHEET
// ═══════════════════════════════════════════════════════════════════════════════
//
// NEW — also never written in the previous chat. Uses ctrl.getSupplierOptions(),
// which was already built into PurchaseOrderDao/SupplierController.

Future<void> showSupplierCompare(
    BuildContext context, String productId, String productName) async {
  final ctrl = Get.find<SupplierController>();
  final options = await ctrl.getSupplierOptions(productId);
  if (!context.mounted) return;
  await showModalBottomSheet(
    context: context,
    backgroundColor: C.card,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
    builder: (_) => _SupplierCompareSheet(
        productId: productId, productName: productName, options: options),
  );
}

class _SupplierCompareSheet extends StatelessWidget {
  final String productId;
  final String productName;
  final List<SupplierOption> options;
  _SupplierCompareSheet(
      {required this.productId,
      required this.productName,
      required this.options});

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<SupplierController>();
    final withCost = options.where((o) => o.costPrice > 0).toList();
    final bestId = withCost.isEmpty ? null : withCost.first.supplierId;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.75),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            margin: const EdgeInsets.only(top: 10),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
                color: C.cardBorder,
                borderRadius: BorderRadius.circular(2)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
            child: Row(children: [
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text('Compare Suppliers',
                        style: TextStyle(
                            color: C.text,
                            fontSize: 15,
                            fontWeight: FontWeight.w700)),
                    Text(productName,
                        style: TextStyle(
                            color: C.textSub, fontSize: 12)),
                  ])),
              GestureDetector(
                  onTap: () => Navigator.of(context).pop(),
                  child: Icon(Icons.close_rounded,
                      color: C.textSub, size: 20)),
            ]),
          ),
          Divider(color: C.cardBorder, height: 20),
          Flexible(
            child: options.isEmpty
                ? Padding(
                    padding: EdgeInsets.all(30),
                    child: Text(
                        'No suppliers linked to this product yet.\n'
                        'Link a supplier from the Products tab first.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: C.textMuted, fontSize: 12)),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                    itemCount: options.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final o = options[i];
                      final isBest = o.supplierId == bestId;
                      final hasCost = o.costPrice > 0;
                      return Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: isBest
                              ? AppColors.green.withOpacity(0.06)
                              : C.bg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                              color: isBest
                                  ? AppColors.green.withOpacity(0.4)
                                  : C.cardBorder),
                        ),
                        child: Row(children: [
                          Expanded(
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                Row(children: [
                                  Text(o.supplierName,
                                      style: TextStyle(
                                          color: C.text,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700)),
                                  if (isBest) ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                          color: AppColors.green,
                                          borderRadius:
                                              BorderRadius.circular(4)),
                                      child: const Text('⭐ Best',
                                          style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 9,
                                              fontWeight: FontWeight.w700)),
                                    ),
                                  ],
                                ]),
                                if (o.company.isNotEmpty)
                                  Text(o.company,
                                      style: TextStyle(
                                          color: C.textMuted,
                                          fontSize: 11)),
                                const SizedBox(height: 4),
                                Text(
                                    hasCost
                                        ? 'Rs ${_fmt(o.costPrice)}  →  ${o.margin.toStringAsFixed(1)}% margin'
                                        : 'No cost set for this supplier',
                                    style: TextStyle(
                                        color: hasCost
                                            ? C.textSub
                                            : C.textMuted,
                                        fontSize: 12)),
                              ])),
                          GestureDetector(
                            onTap: !hasCost
                                ? null
                                : () async {
                                    Navigator.of(context).pop();
                                    SupplierModel? match;
                                    for (final s in ctrl.suppliers) {
                                      if (s.id == o.supplierId) {
                                        match = s;
                                        break;
                                      }
                                    }
                                    if (match != null && context.mounted) {
                                      await showCreateOrderDialog(
                                          context, match);
                                    }
                                  },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 7),
                              decoration: BoxDecoration(
                                  color: hasCost
                                      ? AppColors.primary
                                      : C.cardBorder,
                                  borderRadius: BorderRadius.circular(7)),
                              child: const Text('Order',
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600)),
                            ),
                          ),
                        ]),
                      );
                    },
                  ),
          ),
        ]),
      ),
    );
  }
}
