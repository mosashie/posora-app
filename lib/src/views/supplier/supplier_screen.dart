import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:posora/src/controllers/supplier_controller.dart';
import 'package:posora/src/models/supplier_models.dart';
import 'package:posora/src/models/app_models.dart';
import 'package:posora/db/database_helper.dart';
import 'package:posora/src/theme/ai_app_theme.dart';
import 'package:posora/src/views/supplier/supplier_order_tab.dart';

// ═══════════════════════════════════════════════════════════════════════════════
//  SupplierScreen
// ═══════════════════════════════════════════════════════════════════════════════

class SupplierScreen extends StatelessWidget {
  SupplierScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: C.bg,
      child: Row(children: [
        SizedBox(width: 380, child: _SupplierListPanel()),
        Expanded(child: _SupplierDetailPanel()),
      ]),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  LEFT — list panel (unchanged)
// ═══════════════════════════════════════════════════════════════════════════════

class _SupplierListPanel extends StatelessWidget {
  _SupplierListPanel();

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<SupplierController>();

    return Container(
      decoration: BoxDecoration(
        color: C.sidebar,
        border: Border(right: BorderSide(color: C.cardBorder)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
          decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: C.cardBorder))),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text('Suppliers',
                  style: TextStyle(
                      color: C.text,
                      fontSize: 16,
                      fontWeight: FontWeight.w700)),
              const Spacer(),
              GestureDetector(
                onTap: () => _showSupplierDialog(context),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(8)),
                  child: const Row(children: [
                    Icon(Icons.add_rounded, color: Colors.white, size: 14),
                    SizedBox(width: 5),
                    Text('Add',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600)),
                  ]),
                ),
              ),
            ]),
            const SizedBox(height: 12),
            Obx(() {
              final outstanding = ctrl.totalOutstanding;
              final count = ctrl.outstandingCount;
              return Row(children: [
                _tile('Outstanding', 'Rs ${_fmt(outstanding)}', AppColors.red),
                const SizedBox(width: 8),
                _tile(
                    'Suppliers', '${ctrl.suppliers.length}', AppColors.primary),
                const SizedBox(width: 8),
                _tile('Due', '$count', AppColors.orange),
              ]);
            }),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl.searchController,
              onChanged: (v) => ctrl.searchQuery.value = v,
              style: TextStyle(color: C.text, fontSize: 13),
              decoration: InputDecoration(
                hintText: 'Search by name, phone, company...',
                hintStyle: TextStyle(color: C.textMuted, fontSize: 13),
                prefixIcon:
                    Icon(Icons.search_rounded, color: C.textSub, size: 16),
                suffixIcon: Obx(() => ctrl.searchQuery.value.isNotEmpty
                    ? GestureDetector(
                        onTap: () {
                          ctrl.searchController.clear();
                          ctrl.searchQuery.value = '';
                        },
                        child: Icon(Icons.close_rounded,
                            color: C.textSub, size: 14))
                    : const SizedBox.shrink()),
                filled: true,
                fillColor: C.card,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: C.cardBorder)),
                enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: C.cardBorder)),
                focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide:
                        const BorderSide(color: AppColors.primary, width: 1.5)),
              ),
            ),
          ]),
        ),
        Obx(() => Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(children: [
                _filterTab(ctrl, 'All'),
                const SizedBox(width: 6),
                _filterTab(ctrl, 'Outstanding'),
                const SizedBox(width: 6),
                _filterTab(ctrl, 'Clear'),
                const Spacer(),
                _sortTab(ctrl, 'Name'),
                const SizedBox(width: 4),
                _sortTab(ctrl, 'Balance'),
              ]),
            )),
        Expanded(
          child: Obx(() {
            if (ctrl.isLoading.value)
              return const Center(
                  child: CircularProgressIndicator(color: AppColors.primary));
            final list = ctrl.filteredSuppliers;
            if (list.isEmpty) {
              return Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text('🏭', style: TextStyle(fontSize: 40)),
                const SizedBox(height: 10),
                Text('No suppliers yet',
                    style: TextStyle(
                        color: C.text,
                        fontSize: 14,
                        fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Text('Tap + Add to add your first supplier',
                    style: TextStyle(color: C.textSub, fontSize: 12)),
              ]));
            }
            return ListView.separated(
              padding: const EdgeInsets.only(bottom: 16),
              itemCount: list.length,
              separatorBuilder: (_, __) =>
                  Divider(color: C.cardBorder, height: 1),
              itemBuilder: (_, i) => _SupplierTile(supplier: list[i]),
            );
          }),
        ),
      ]),
    );
  }

  Widget _tile(String label, String value, Color color) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
              color: color.withOpacity(0.08),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: color.withOpacity(0.25))),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label,
                style: TextStyle(
                    color: color.withOpacity(0.8),
                    fontSize: 9,
                    fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text(value,
                style: TextStyle(
                    color: color, fontSize: 13, fontWeight: FontWeight.w800),
                maxLines: 1,
                overflow: TextOverflow.ellipsis),
          ]),
        ),
      );

  Widget _filterTab(SupplierController ctrl, String v) {
    final active = ctrl.filterStatus.value == v;
    return GestureDetector(
      onTap: () => ctrl.filterStatus.value = v,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color:
              active ? AppColors.primary.withOpacity(0.15) : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
              color: active
                  ? AppColors.primary.withOpacity(0.4)
                  : Colors.transparent),
        ),
        child: Text(v,
            style: TextStyle(
                color: active ? AppColors.primary : C.textMuted,
                fontSize: 11,
                fontWeight: active ? FontWeight.w600 : FontWeight.w400)),
      ),
    );
  }

  Widget _sortTab(SupplierController ctrl, String v) {
    final active = ctrl.sortBy.value == v;
    return GestureDetector(
      onTap: () => ctrl.sortBy.value = v,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: active ? C.card : Colors.transparent,
          borderRadius: BorderRadius.circular(5),
          border: Border.all(color: active ? C.cardBorder : Colors.transparent),
        ),
        child: Text(v,
            style:
                TextStyle(color: active ? C.text : C.textMuted, fontSize: 10)),
      ),
    );
  }
}

// ─── Supplier tile ────────────────────────────────────────────────────────────

class _SupplierTile extends StatelessWidget {
  final SupplierModel supplier;
  _SupplierTile({required this.supplier});

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<SupplierController>();
    final isSelected = ctrl.selectedSupplier.value?.id == supplier.id;

    return GestureDetector(
      onTap: () => ctrl.openDetail(supplier),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        color: isSelected
            ? AppColors.primary.withOpacity(0.07)
            : Colors.transparent,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: supplier.balanceColor.withOpacity(0.12),
              shape: BoxShape.circle,
              border: Border.all(
                  color:
                      supplier.balanceColor.withOpacity(isSelected ? 0.8 : 0.3),
                  width: isSelected ? 2 : 1.5),
            ),
            child: Center(
                child: Text(supplier.initials,
                    style: TextStyle(
                        color: supplier.balanceColor,
                        fontSize: 13,
                        fontWeight: FontWeight.w700))),
          ),
          const SizedBox(width: 12),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(supplier.name,
                    style: TextStyle(
                        color: C.text,
                        fontSize: 13,
                        fontWeight: FontWeight.w600),
                    overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(
                    supplier.company.isNotEmpty
                        ? '${supplier.company}  ·  ${supplier.phone}'
                        : supplier.phone,
                    style: TextStyle(color: C.textSub, fontSize: 11),
                    overflow: TextOverflow.ellipsis),
              ])),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(
              supplier.balance > 0
                  ? 'Rs ${_fmt(supplier.balance)}'
                  : supplier.balance < 0
                      ? '+ Rs ${_fmt(supplier.balance.abs())}'
                      : 'Clear',
              style: TextStyle(
                  color: supplier.balance > 0
                      ? AppColors.red
                      : supplier.balance < 0
                          ? AppColors.green
                          : C.textMuted,
                  fontSize: 13,
                  fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 3),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                  color: supplier.balanceColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(4)),
              child: Text(
                supplier.balance > 0
                    ? 'Outstanding'
                    : supplier.balance < 0
                        ? 'Credit'
                        : 'Clear',
                style: TextStyle(
                    color: supplier.balanceColor,
                    fontSize: 9,
                    fontWeight: FontWeight.w700),
              ),
            ),
          ]),
          const SizedBox(width: 6),
          Icon(Icons.chevron_right_rounded,
              size: 16, color: isSelected ? AppColors.primary : C.textMuted),
        ]),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  RIGHT — detail panel
// ═══════════════════════════════════════════════════════════════════════════════

class _SupplierDetailPanel extends StatelessWidget {
  const _SupplierDetailPanel();

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<SupplierController>();
    return Obx(() {
      final s = ctrl.selectedSupplier.value;
      if (s == null) return _EmptyState();
      final fresh = ctrl.suppliers.firstWhereOrNull((x) => x.id == s.id) ?? s;
      return _SupplierDetail(supplier: fresh);
    });
  }
}

class _EmptyState extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                  color: C.card,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: C.cardBorder)),
              child: const Center(
                  child: Text('🏭', style: TextStyle(fontSize: 32)))),
          const SizedBox(height: 16),
          Text('Select a supplier',
              style: TextStyle(
                  color: C.text, fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text('View transaction history and\nrecord bills or payments',
              textAlign: TextAlign.center,
              style: TextStyle(color: C.textSub, fontSize: 13)),
        ]),
      );
}

class _SupplierDetail extends StatefulWidget {
  final SupplierModel supplier;
  const _SupplierDetail({required this.supplier});
  @override
  State<_SupplierDetail> createState() => _SupplierDetailState();
}

class _SupplierDetailState extends State<_SupplierDetail> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      _SupplierHeader(supplier: widget.supplier),
      Divider(color: C.cardBorder, height: 1),
      _ActionBar(supplier: widget.supplier),
      Container(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
        decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: C.cardBorder))),
        child: Row(children: [
          _tabBtn('📋 Transactions', 0),
          const SizedBox(width: 6),
          _tabBtn('📦 Products', 1),
          const SizedBox(width: 6),
          _tabBtn('🚚 Orders', 2),
        ]),
      ),
      Expanded(
        child: _tab == 0
            ? _TxnHistory(supplier: widget.supplier)
            : _tab == 1
                ? _SupplierProducts(supplier: widget.supplier)
                : SupplierOrdersTab(supplier: widget.supplier), // ← ADD
      ),
    ]);
  }

  Widget _tabBtn(String label, int idx) {
    final active = _tab == idx;
    return GestureDetector(
      onTap: () => setState(() => _tab = idx),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          border: Border(
              bottom: BorderSide(
                  color: active ? AppColors.primary : Colors.transparent,
                  width: 2)),
        ),
        child: Text(label,
            style: TextStyle(
                color: active ? AppColors.primary : C.textSub,
                fontSize: 12,
                fontWeight: active ? FontWeight.w700 : FontWeight.w400)),
      ),
    );
  }
}

// ─── Header ───────────────────────────────────────────────────────────────────

class _SupplierHeader extends StatelessWidget {
  final SupplierModel supplier;
  _SupplierHeader({required this.supplier});

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<SupplierController>();
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 18),
      color: C.bg,
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 54,
          height: 54,
          decoration: BoxDecoration(
            color: supplier.balanceColor.withOpacity(0.12),
            shape: BoxShape.circle,
            border: Border.all(
                color: supplier.balanceColor.withOpacity(0.4), width: 2),
          ),
          child: Center(
              child: Text(supplier.initials,
                  style: TextStyle(
                      color: supplier.balanceColor,
                      fontSize: 18,
                      fontWeight: FontWeight.w700))),
        ),
        const SizedBox(width: 14),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(supplier.name,
              style: TextStyle(
                  color: C.text, fontSize: 17, fontWeight: FontWeight.w700)),
          if (supplier.company.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(supplier.company,
                style: TextStyle(color: C.textSub, fontSize: 13)),
          ],
          if (supplier.phone.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(supplier.phone,
                style: TextStyle(color: C.textMuted, fontSize: 12)),
          ],
          const SizedBox(height: 10),
          Row(children: [
            _chip(
              icon: Icons.account_balance_wallet_rounded,
              label: supplier.balance > 0
                  ? 'Owe: Rs ${_fmt(supplier.balance)}'
                  : supplier.balance < 0
                      ? 'Credit: Rs ${_fmt(supplier.balance.abs())}'
                      : 'Balance: Clear',
              color: supplier.balance > 0 ? AppColors.red : AppColors.green,
            ),
            const SizedBox(width: 8),
            _chip(
                icon: Icons.receipt_long_rounded,
                label: 'Billed: Rs ${_fmt(supplier.totalBilled)}',
                color: AppColors.orange),
            const SizedBox(width: 8),
            _chip(
                icon: Icons.payments_rounded,
                label: 'Paid: Rs ${_fmt(supplier.totalPaid)}',
                color: AppColors.primary),
          ]),
        ])),
        Column(children: [
          GestureDetector(
            onTap: () => _showSupplierDialog(context, supplier: supplier),
            child: Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                  color: C.card,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: C.cardBorder)),
              child: Icon(Icons.edit_rounded, color: C.textSub, size: 15),
            ),
          ),
          GestureDetector(
            onTap: () => ctrl.selectedSupplier.value = null,
            child: Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                  color: C.card,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: C.cardBorder)),
              child: Icon(Icons.close_rounded, color: C.textSub, size: 15),
            ),
          ),
        ]),
      ]),
    );
  }

  Widget _chip(
          {required IconData icon,
          required String label,
          required Color color}) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
            color: color.withOpacity(0.08),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: color.withOpacity(0.2))),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 5),
          Text(label,
              style: TextStyle(
                  color: color, fontSize: 11, fontWeight: FontWeight.w600)),
        ]),
      );
}

// ─── Action bar ───────────────────────────────────────────────────────────────

class _ActionBar extends StatelessWidget {
  final SupplierModel supplier;
  _ActionBar({required this.supplier});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
      color: C.card.withOpacity(0.4),
      child: Row(children: [
        Expanded(
            child: Text(
          supplier.balance > 0
              ? 'You owe Rs ${_fmt(supplier.balance)} to ${supplier.name}'
              : supplier.balance < 0
                  ? '${supplier.name} owes you Rs ${_fmt(supplier.balance.abs())}'
                  : 'All settled with ${supplier.name}',
          style: TextStyle(
              color: supplier.balance > 0
                  ? AppColors.red
                  : supplier.balance < 0
                      ? AppColors.green
                      : C.textSub,
              fontSize: 12,
              fontWeight: FontWeight.w500),
        )),
        const SizedBox(width: 12),
        GestureDetector(
          onTap: () => _showBillDialog(context, supplier),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            margin: const EdgeInsets.only(right: 8),
            decoration: BoxDecoration(
              color: AppColors.orange.withOpacity(0.12),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.orange.withOpacity(0.4)),
            ),
            child: const Row(children: [
              Icon(Icons.receipt_long_rounded,
                  color: AppColors.orange, size: 14),
              SizedBox(width: 6),
              Text('Add Bill',
                  style: TextStyle(
                      color: AppColors.orange,
                      fontSize: 12,
                      fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
        GestureDetector(
          onTap: () => _showPaymentDialog(context, supplier),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(
                color: AppColors.green, borderRadius: BorderRadius.circular(8)),
            child: const Row(children: [
              Icon(Icons.payments_rounded, color: Colors.white, size: 14),
              SizedBox(width: 6),
              Text('Pay Supplier',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      ]),
    );
  }
}

// ─── Transaction history ──────────────────────────────────────────────────────

class _TxnHistory extends StatelessWidget {
  final SupplierModel supplier;
  _TxnHistory({required this.supplier});

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<SupplierController>();
    return FutureBuilder<List<SupplierPaymentModel>>(
      future: ctrl.loadTransactions(supplier.id),
      builder: (context, snap) {
        final txns = snap.data ?? [];
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(
              child: CircularProgressIndicator(color: AppColors.primary));
        }
        if (txns.isEmpty) {
          return Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('📋', style: TextStyle(fontSize: 36)),
            const SizedBox(height: 10),
            Text('No transactions yet',
                style: TextStyle(color: C.textSub, fontSize: 13)),
          ]));
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Text('Transaction History  (${txns.length})',
                style: TextStyle(
                    color: C.textSub,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.5)),
          ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              itemCount: txns.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (_, i) => _TxnCard(txn: txns[i]),
            ),
          ),
        ]);
      },
    );
  }
}

// ─── Transaction card ─────────────────────────────────────────────────────────

class _TxnCard extends StatelessWidget {
  final SupplierPaymentModel txn;
  _TxnCard({required this.txn});

  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec'
  ];

  @override
  Widget build(BuildContext context) {
    final isBill = txn.type == SupplierTxnType.bill;
    final color = txn.type.color;
    final icon = txn.type.icon;

    return Container(
      decoration: BoxDecoration(
        color: C.card,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
            color: isBill
                ? AppColors.orange.withOpacity(0.2)
                : AppColors.green.withOpacity(0.2)),
      ),
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                    color: color.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(9)),
                child: Icon(icon, size: 17, color: color)),
            const SizedBox(width: 12),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Row(children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                          color: color.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(4)),
                      child: Text(txn.type.label,
                          style: TextStyle(
                              color: color,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.3)),
                    ),
                    if (txn.reference.isNotEmpty) ...[
                      const SizedBox(width: 7),
                      Text(txn.reference,
                          style: TextStyle(color: C.textMuted, fontSize: 11)),
                    ],
                  ]),
                  const SizedBox(height: 3),
                  Text(
                    '${txn.createdAt.day} ${_months[txn.createdAt.month - 1]} ${txn.createdAt.year}'
                    '${txn.paymentMethod.isNotEmpty ? '  ·  ${txn.paymentMethod}' : ''}',
                    style: TextStyle(color: C.textSub, fontSize: 11),
                  ),
                  // ── Show product items if any ─────────────────────────────
                  if (txn.note.isNotEmpty && txn.note.startsWith('ITEMS:')) ...[
                    const SizedBox(height: 4),
                    ..._parseItems(txn.note).map((item) => Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Row(children: [
                            Icon(Icons.inventory_2_rounded,
                                size: 10, color: C.textMuted),
                            const SizedBox(width: 4),
                            Text(item,
                                style:
                                    TextStyle(color: C.textSub, fontSize: 10)),
                          ]),
                        )),
                  ],
                ])),
            Text('${isBill ? '- ' : '+ '} Rs ${_fmt(txn.amount)}',
                style: TextStyle(
                    color: color, fontSize: 14, fontWeight: FontWeight.w700)),
          ]),
        ),
        if (txn.note.isNotEmpty && !txn.note.startsWith('ITEMS:')) ...[
          Divider(color: C.cardBorder.withOpacity(0.5), height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(children: [
              Icon(Icons.notes_rounded, size: 12, color: C.textMuted),
              const SizedBox(width: 6),
              Expanded(
                  child: Text(txn.note,
                      style: TextStyle(color: C.textSub, fontSize: 11))),
            ]),
          ),
        ],
      ]),
    );
  }

  // Parse "ITEMS:ProductA x3 Rs500, ProductB x1 Rs200"
  List<String> _parseItems(String note) {
    final raw = note.replaceFirst('ITEMS:', '').trim();
    return raw
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }
}

// ─── Supplier products tab ────────────────────────────────────────────────────

class _SupplierProducts extends StatefulWidget {
  final SupplierModel supplier;
  const _SupplierProducts({required this.supplier});
  @override
  State<_SupplierProducts> createState() => _SupplierProductsState();
}

class _SupplierProductsState extends State<_SupplierProducts> {
  List<Map<String, dynamic>> _products = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(_SupplierProducts old) {
    super.didUpdateWidget(old);
    if (old.supplier.id != widget.supplier.id) _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final ctrl = Get.find<SupplierController>();
    final list = await ctrl.getProductsForSupplier(widget.supplier.id);
    if (mounted)
      setState(() {
        _products = list;
        _loading = false;
      });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading)
      return const Center(
          child: CircularProgressIndicator(color: AppColors.primary));

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
        child: Row(children: [
          Text('Linked Products  (${_products.length})',
              style: TextStyle(
                  color: C.textSub,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5)),
          const Spacer(),
          GestureDetector(
            onTap: () async {
              await _showLinkProductDialog(context, widget.supplier);
              _load();
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.1),
                borderRadius: BorderRadius.circular(7),
                border: Border.all(color: AppColors.primary.withOpacity(0.3)),
              ),
              child: const Row(children: [
                Icon(Icons.link_rounded, color: AppColors.primary, size: 13),
                SizedBox(width: 5),
                Text('Link Product',
                    style: TextStyle(
                        color: AppColors.primary,
                        fontSize: 11,
                        fontWeight: FontWeight.w600)),
              ]),
            ),
          ),
        ]),
      ),
      if (_products.isEmpty)
        Expanded(
            child: Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('📦', style: TextStyle(fontSize: 36)),
          const SizedBox(height: 10),
          Text('No products linked yet',
              style: TextStyle(color: C.textSub, fontSize: 13)),
        ])))
      else
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            itemCount: _products.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (_, i) {
              final p = _products[i];
              final isPrimary = (p['is_primary'] as int? ?? 0) == 1;
              final supplierCost = (p['supplier_cost'] as num? ?? 0).toDouble();
              final sellPrice = (p['price'] as num? ?? 0).toDouble();
              final margin = supplierCost > 0
                  ? ((sellPrice - supplierCost) / sellPrice * 100)
                  : 0.0;

              return Container(
                decoration: BoxDecoration(
                    color: C.card,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                        color: isPrimary
                            ? AppColors.primary.withOpacity(0.3)
                            : C.cardBorder)),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(children: [
                    Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                            color: AppColors.primary.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(9)),
                        child: Center(
                            child: Text(p['emoji'] as String? ?? '📦',
                                style: const TextStyle(fontSize: 20)))),
                    const SizedBox(width: 12),
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Row(children: [
                            Text(p['name'] as String,
                                style: TextStyle(
                                    color: C.text,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600)),
                            if (isPrimary) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                    color: AppColors.primary.withOpacity(0.12),
                                    borderRadius: BorderRadius.circular(4)),
                                child: const Text('Primary',
                                    style: TextStyle(
                                        color: AppColors.primary,
                                        fontSize: 9,
                                        fontWeight: FontWeight.w700)),
                              ),
                            ],
                          ]),
                          const SizedBox(height: 3),
                          Row(children: [
                            Text('Cost: Rs ${_fmt(supplierCost)}',
                                style: const TextStyle(
                                    color: AppColors.orange, fontSize: 11)),
                            const SizedBox(width: 10),
                            Text('Sell: Rs ${_fmt(sellPrice)}',
                                style: const TextStyle(
                                    color: AppColors.green, fontSize: 11)),
                            if (supplierCost > 0) ...[
                              const SizedBox(width: 10),
                              Text('Margin: ${margin.toStringAsFixed(1)}%',
                                  style: TextStyle(
                                      color: margin > 20
                                          ? AppColors.green
                                          : AppColors.orange,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600)),
                            ],
                          ]),
                          Text('Stock: ${p['stock']} ${p['unit'] ?? 'pcs'}',
                              style:
                                  TextStyle(color: C.textMuted, fontSize: 10)),
                        ])),
                    Column(children: [
                      if (!isPrimary)
                        GestureDetector(
                          onTap: () async {
                            await Get.find<SupplierController>()
                                .setPrimarySupplier(
                                    p['id'] as String, widget.supplier.id);
                            _load();
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            margin: const EdgeInsets.only(bottom: 5),
                            decoration: BoxDecoration(
                                color: AppColors.primary.withOpacity(0.08),
                                borderRadius: BorderRadius.circular(5)),
                            child: const Text('Set Primary',
                                style: TextStyle(
                                    color: AppColors.primary,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w600)),
                          ),
                        ),
                      GestureDetector(
                        onTap: () async {
                          await Get.find<SupplierController>().unlinkProduct(
                              p['id'] as String, widget.supplier.id);
                          _load();
                        },
                        child: Container(
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                              color: AppColors.red.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(5)),
                          child: const Icon(Icons.link_off_rounded,
                              color: AppColors.red, size: 14),
                        ),
                      ),
                    ]),
                  ]),
                ),
              );
            },
          ),
        ),
    ]);
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  CHANGED: Add Bill Dialog — now includes product rows with qty + updates stock
// ═══════════════════════════════════════════════════════════════════════════════

class _BillItem {
  final Map<String, dynamic> product;
  final TextEditingController qtyCtrl;
  final TextEditingController costCtrl;

  _BillItem({required this.product})
      : qtyCtrl = TextEditingController(text: '1'),
        costCtrl = TextEditingController(
            text: (product['cost_price'] as num? ?? 0) > 0
                ? (product['cost_price'] as num).toStringAsFixed(0)
                : '');

  double get qty => double.tryParse(qtyCtrl.text) ?? 0;
  double get cost => double.tryParse(costCtrl.text) ?? 0;
  double get subtotal => qty * cost;
  String get name => product['name'] as String;
  String get id => product['id'] as String;
  String get unit => product['unit'] as String? ?? 'pcs';

  void dispose() {
    qtyCtrl.dispose();
    costCtrl.dispose();
  }
}

void _showBillDialog(BuildContext context, SupplierModel supplier) async {
  final ctrl = Get.find<SupplierController>();
  final linkedProducts = await ctrl.getProductsForSupplier(supplier.id);
  if (!context.mounted) return;
  await showDialog(
    context: context,
    builder: (_) =>
        _BillDialog(supplier: supplier, linkedProducts: linkedProducts),
  );
}

// ignore: must_be_immutable
class _BillDialog extends StatefulWidget {
  final SupplierModel supplier;
  final List<Map<String, dynamic>> linkedProducts;
  const _BillDialog({required this.supplier, required this.linkedProducts});
  @override
  State<_BillDialog> createState() => _BillDialogState();
}

class _BillDialogState extends State<_BillDialog> {
  final ctrl = Get.find<SupplierController>();
  final refCtrl = TextEditingController();
  final notCtrl = TextEditingController();
  final manualAmt = TextEditingController();
  final paidNow = TextEditingController();
  final billItems = <_BillItem>[];
  bool useManual = false;

  @override
  void dispose() {
    refCtrl.dispose();
    notCtrl.dispose();
    manualAmt.dispose();
    paidNow.dispose();
    for (final item in billItems) item.dispose();
    super.dispose();
  }

  double get itemsTotal => billItems.fold(0.0, (s, i) => s + i.subtotal);

  Future<void> _confirm() async {
    final double total = billItems.isNotEmpty
        ? itemsTotal
        : double.tryParse(manualAmt.text) ?? 0.0;

    if (total <= 0) {
      Get.snackbar('Required', 'Enter a valid bill amount',
          backgroundColor: C.card, colorText: AppColors.red);
      return;
    }

    String note = notCtrl.text.trim();
    if (billItems.isNotEmpty) {
      final summary = billItems
          .map((i) =>
              '${i.name} x${i.qty.toStringAsFixed(0)} Rs${_fmt(i.subtotal)}')
          .join(', ');
      note = 'ITEMS:${summary}${note.isNotEmpty ? " | $note" : ""}';
    }

    await ctrl.recordBill(
      supplierId: widget.supplier.id,
      amount: total,
      reference: refCtrl.text.trim(),
      note: note,
    );

    final paid = double.tryParse(paidNow.text) ?? 0;
    if (paid > 0) {
      await ctrl.recordPayment(
        supplierId: widget.supplier.id,
        amount: paid.clamp(0.0, total),
        paymentMethod: 'Cash',
        reference: refCtrl.text.trim(),
        note: 'Paid on bill receipt',
      );
    }

    if (billItems.isNotEmpty) {
      final db = await DatabaseHelper.instance.database;
      for (final item in billItems) {
        if (item.qty > 0) {
          await db.rawUpdate(
            'UPDATE products SET stock = stock + ?, updated_at = ? WHERE id = ?',
            [item.qty.toInt(), DateTime.now().toIso8601String(), item.id],
          );
        }
        if (item.cost > 0) {
          await db.rawUpdate(
            'UPDATE product_suppliers SET cost_price = ? WHERE product_id = ? AND supplier_id = ?',
            [item.cost, item.id, widget.supplier.id],
          );
        }
      }
      DatabaseHelper.instance.notifyChange('products');
    }

    if (mounted) Navigator.of(context).pop();
    // Controllers disposed by State.dispose() automatically
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        width: 520,
        constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.88),
        decoration: BoxDecoration(
            color: C.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: C.cardBorder)),
        child: Column(children: [
          // Header
          Container(
            padding: const EdgeInsets.fromLTRB(20, 18, 16, 16),
            decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: C.cardBorder))),
            child: Row(children: [
              Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                      color: AppColors.orange.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(10)),
                  child: const Icon(Icons.receipt_long_rounded,
                      color: AppColors.orange, size: 18)),
              const SizedBox(width: 10),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text('Add Bill',
                        style: TextStyle(
                            color: C.text,
                            fontSize: 15,
                            fontWeight: FontWeight.w700)),
                    Text(widget.supplier.name,
                        style: TextStyle(color: C.textSub, fontSize: 12)),
                  ])),
              GestureDetector(
                  onTap: () => Get.back(),
                  child: Icon(Icons.close_rounded, color: C.textSub, size: 20)),
            ]),
          ),

          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Current balance
                    if (widget.supplier.balance > 0)
                      Container(
                        margin: const EdgeInsets.only(bottom: 14),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                            color: AppColors.orange.withOpacity(0.06),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                                color: AppColors.orange.withOpacity(0.2))),
                        child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Current Outstanding',
                                  style: TextStyle(
                                      color: C.textSub, fontSize: 12)),
                              Text('Rs ${_fmt(widget.supplier.balance)}',
                                  style: const TextStyle(
                                      color: AppColors.orange,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700)),
                            ]),
                      ),

                    // ── Product rows ──────────────────────────────────────
                    if (widget.linkedProducts.isNotEmpty) ...[
                      Row(children: [
                        Text('Products Received',
                            style: TextStyle(
                                color: C.textSub,
                                fontSize: 11,
                                fontWeight: FontWeight.w600)),
                        const Spacer(),
                        // Add product row button
                        GestureDetector(
                          onTap: () {
                            // Show picker to add a product row
                            _showProductPicker(context, widget.linkedProducts,
                                billItems, () => setState(() {}));
                          },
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
                      if (billItems.isEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          decoration: BoxDecoration(
                              color: C.bg,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                  color: C.cardBorder,
                                  style: BorderStyle.solid)),
                          child: Center(
                              child: Text(
                                  'Tap "Add Product" to add received items',
                                  style: TextStyle(
                                      color: C.textMuted, fontSize: 12))),
                        )
                      else
                        // Column header
                        Column(children: [
                          // Table header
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
                              const SizedBox(width: 8),
                              SizedBox(
                                  width: 70,
                                  child: Text('Qty',
                                      style: TextStyle(
                                          color: C.textSub,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w600))),
                              const SizedBox(width: 8),
                              SizedBox(
                                  width: 80,
                                  child: Text('Cost/unit',
                                      style: TextStyle(
                                          color: C.textSub,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w600))),
                              const SizedBox(width: 8),
                              SizedBox(
                                  width: 70,
                                  child: Text('Subtotal',
                                      style: TextStyle(
                                          color: C.textSub,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w600))),
                              const SizedBox(width: 28),
                            ]),
                          ),
                          ...billItems.map((item) => Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 8),
                                  decoration: BoxDecoration(
                                      color: C.bg,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: C.cardBorder)),
                                  child: Row(children: [
                                    Expanded(
                                        flex: 4,
                                        child: Text(item.name,
                                            style: TextStyle(
                                                color: C.text, fontSize: 12),
                                            overflow: TextOverflow.ellipsis)),
                                    const SizedBox(width: 8),
                                    SizedBox(
                                        width: 70,
                                        child: TextField(
                                          controller: item.qtyCtrl,
                                          keyboardType: TextInputType.number,
                                          inputFormatters: [
                                            FilteringTextInputFormatter.allow(
                                                RegExp(r'[\d.]'))
                                          ],
                                          onChanged: (_) => setState(() {}),
                                          style: TextStyle(
                                              color: C.text, fontSize: 12),
                                          decoration: InputDecoration(
                                            suffixText: item.unit,
                                            suffixStyle: TextStyle(
                                                color: C.textMuted,
                                                fontSize: 10),
                                            filled: true,
                                            fillColor: C.card,
                                            contentPadding:
                                                const EdgeInsets.symmetric(
                                                    horizontal: 8, vertical: 6),
                                            border: OutlineInputBorder(
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                                borderSide: BorderSide(
                                                    color: C.cardBorder)),
                                            enabledBorder: OutlineInputBorder(
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                                borderSide: BorderSide(
                                                    color: C.cardBorder)),
                                            focusedBorder: OutlineInputBorder(
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                                borderSide: const BorderSide(
                                                    color: AppColors.primary,
                                                    width: 1.5)),
                                          ),
                                        )),
                                    const SizedBox(width: 8),
                                    SizedBox(
                                        width: 80,
                                        child: TextField(
                                          controller: item.costCtrl,
                                          keyboardType: const TextInputType
                                              .numberWithOptions(decimal: true),
                                          inputFormatters: [
                                            FilteringTextInputFormatter.allow(
                                                RegExp(r'[\d.]'))
                                          ],
                                          onChanged: (_) => setState(() {}),
                                          style: TextStyle(
                                              color: C.text, fontSize: 12),
                                          decoration: InputDecoration(
                                            prefixText: 'Rs ',
                                            prefixStyle: TextStyle(
                                                color: C.textMuted,
                                                fontSize: 10),
                                            filled: true,
                                            fillColor: C.card,
                                            contentPadding:
                                                const EdgeInsets.symmetric(
                                                    horizontal: 8, vertical: 6),
                                            border: OutlineInputBorder(
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                                borderSide: BorderSide(
                                                    color: C.cardBorder)),
                                            enabledBorder: OutlineInputBorder(
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                                borderSide: BorderSide(
                                                    color: C.cardBorder)),
                                            focusedBorder: OutlineInputBorder(
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                                borderSide: const BorderSide(
                                                    color: AppColors.primary,
                                                    width: 1.5)),
                                          ),
                                        )),
                                    const SizedBox(width: 8),
                                    SizedBox(
                                        width: 70,
                                        child: Text('Rs ${_fmt(item.subtotal)}',
                                            style: const TextStyle(
                                                color: AppColors.green,
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600))),
                                    GestureDetector(
                                      onTap: () {
                                        setState(() => billItems.remove(item));
                                        item.dispose(); // dispose AFTER rebuild
                                      },
                                      child: const Icon(Icons.close_rounded,
                                          size: 16, color: AppColors.red),
                                    ),
                                  ]),
                                ),
                              )),
                          // Total row
                          if (billItems.isNotEmpty)
                            Container(
                              margin: const EdgeInsets.only(top: 4),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 8),
                              decoration: BoxDecoration(
                                  color: AppColors.orange.withOpacity(0.06),
                                  borderRadius: BorderRadius.circular(8)),
                              child: Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    Text('Bill Total: ',
                                        style: TextStyle(
                                            color: C.textSub, fontSize: 12)),
                                    Text('Rs ${_fmt(itemsTotal)}',
                                        style: const TextStyle(
                                            color: AppColors.orange,
                                            fontSize: 14,
                                            fontWeight: FontWeight.w800)),
                                  ]),
                            ),
                        ]),
                      const SizedBox(height: 14),
                    ],

                    // Manual amount if no linked products
                    if (widget.linkedProducts.isEmpty || useManual) ...[
                      Text('Bill Amount (Rs) *',
                          style: TextStyle(
                              color: C.textSub,
                              fontSize: 11,
                              fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      _dlgField('Bill Amount (Rs) *', manualAmt,
                          hint: '0',
                          keyboard: const TextInputType.numberWithOptions(
                              decimal: true),
                          formatters: [
                            FilteringTextInputFormatter.allow(RegExp(r'[\d.]'))
                          ],
                          autofocus: widget.linkedProducts.isEmpty),
                      const SizedBox(height: 14),
                    ],

                    // Reference + note
                    _dlgField('Invoice / Bill No.', refCtrl,
                        hint: 'e.g. INV-001'),
                    const SizedBox(height: 14),
                    _dlgField('Note (optional)', notCtrl,
                        hint: 'e.g. Monthly stock delivery'),
                    const SizedBox(height: 14),

                    // ── Amount paid now ───────────────────────────────────
                    Text('Amount Paid Now (Rs)',
                        style: TextStyle(
                            color: C.textSub,
                            fontSize: 11,
                            fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: paidNow,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[\d.]'))
                      ],
                      onChanged: (_) => setState(() {}),
                      style: TextStyle(color: C.text, fontSize: 14),
                      decoration: InputDecoration(
                        hintText: '0  (leave empty if nothing paid yet)',
                        hintStyle: TextStyle(color: C.textMuted, fontSize: 12),
                        prefixText: 'Rs  ',
                        prefixStyle: TextStyle(color: C.textSub, fontSize: 13),
                        filled: true,
                        fillColor: C.bg,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 12),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(color: C.cardBorder)),
                        enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(color: C.cardBorder)),
                        focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: const BorderSide(
                                color: AppColors.green, width: 1.5)),
                      ),
                    ),
                    const SizedBox(height: 6),
                    // Quick fill buttons
                    Builder(builder: (_) {
                      final total = billItems.isNotEmpty
                          ? billItems.fold(0.0, (s, i) => s + i.subtotal)
                          : double.tryParse(manualAmt.text) ?? 0;
                      if (total <= 0) return const SizedBox.shrink();
                      final paid = double.tryParse(paidNow.text) ?? 0;
                      final remaining = total - paid;
                      return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              _quickPayBtn('Full', total, paidNow, setState),
                              const SizedBox(width: 6),
                              _quickPayBtn(
                                  'Half', total / 2, paidNow, setState),
                              const SizedBox(width: 6),
                              _quickPayBtn('Rs 5,000', 5000, paidNow, setState),
                              const SizedBox(width: 6),
                              _quickPayBtn(
                                  'Rs 10,000', 10000, paidNow, setState),
                            ]),
                            if (paid > 0) ...[
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 8),
                                decoration: BoxDecoration(
                                  color: remaining <= 0
                                      ? AppColors.green.withOpacity(0.06)
                                      : AppColors.orange.withOpacity(0.06),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                      color: remaining <= 0
                                          ? AppColors.green.withOpacity(0.2)
                                          : AppColors.orange.withOpacity(0.2)),
                                ),
                                child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text('Bill: Rs ${_fmt(total)}',
                                          style: TextStyle(
                                              color: C.textSub, fontSize: 12)),
                                      Text('Paid: Rs ${_fmt(paid)}',
                                          style: const TextStyle(
                                              color: AppColors.green,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600)),
                                      Text(
                                        remaining > 0
                                            ? 'Remaining: Rs ${_fmt(remaining)}'
                                            : 'Fully Paid ✅',
                                        style: TextStyle(
                                            color: remaining > 0
                                                ? AppColors.orange
                                                : AppColors.green,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600),
                                      ),
                                    ]),
                              ),
                            ],
                          ]);
                    }),
                    const SizedBox(height: 18),

                    // Confirm button
                    GestureDetector(
                      onTap: () async {
                        final total = billItems.isNotEmpty
                            ? itemsTotal
                            : double.tryParse(manualAmt.text) ?? 0;

                        if (total <= 0) {
                          Get.snackbar('Required', 'Enter a valid bill amount',
                              backgroundColor: C.card,
                              colorText: AppColors.red);
                          return;
                        }

                        // Build note with product summary
                        String note = notCtrl.text.trim();
                        if (billItems.isNotEmpty) {
                          final summary = billItems
                              .map((i) =>
                                  '${i.name} x${i.qty.toStringAsFixed(0)} Rs${_fmt(i.subtotal)}')
                              .join(', ');
                          note =
                              'ITEMS:$summary${note.isNotEmpty ? ' | $note' : ''}';
                        }

                        // Record bill
                        await ctrl.recordBill(
                          supplierId: widget.supplier.id,
                          amount: total,
                          reference: refCtrl.text.trim(),
                          note: note,
                        );

                        // Record partial/full payment if paid now
                        final paid = double.tryParse(paidNow.text) ?? 0;
                        if (paid > 0) {
                          await ctrl.recordPayment(
                            supplierId: widget.supplier.id,
                            amount: paid.clamp(0.0, total.toDouble()),
                            paymentMethod: 'Cash',
                            reference: refCtrl.text.trim(),
                            note: 'Paid on bill receipt',
                          );
                        }

                        // ── Update product stocks ─────────────────────────
                        if (billItems.isNotEmpty) {
                          final db = await DatabaseHelper.instance.database;
                          for (final item in billItems) {
                            if (item.qty > 0) {
                              await db.rawUpdate('''
                              UPDATE products
                              SET stock      = stock + ?,
                                  updated_at = ?
                              WHERE id = ?
                            ''', [
                                item.qty.toInt(),
                                DateTime.now().toIso8601String(),
                                item.id,
                              ]);
                            }
                            // Update supplier cost price in product_suppliers
                            if (item.cost > 0) {
                              await db.rawUpdate('''
                              UPDATE product_suppliers
                              SET cost_price = ?
                              WHERE product_id = ? AND supplier_id = ?
                            ''', [item.cost, item.id, widget.supplier.id]);
                            }
                          }
                          // Notify all screens to refresh stock
                          DatabaseHelper.instance.notifyChange('products');
                        }

                        Get.back();
                        // State.dispose() handles controller cleanup
                      },
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        decoration: BoxDecoration(
                            color: AppColors.orange,
                            borderRadius: BorderRadius.circular(10)),
                        child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.receipt_long_rounded,
                                  color: Colors.white, size: 18),
                              SizedBox(width: 8),
                              Text('Record Bill & Update Stock',
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700)),
                            ]),
                      ),
                    ),
                  ]),
            ),
          ),
        ]),
      ),
    );
  }
}

// ─── Product picker sheet ─────────────────────────────────────────────────────

void _showProductPicker(
    BuildContext context,
    List<Map<String, dynamic>> products,
    List<_BillItem> billItems,
    VoidCallback onAdded) {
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
            color: C.cardBorder, borderRadius: BorderRadius.circular(2)),
      ),
      Padding(
        padding: EdgeInsets.fromLTRB(20, 14, 20, 10),
        child: Align(
            alignment: Alignment.centerLeft,
            child: Text('Select Product to Add',
                style: TextStyle(
                    color: C.text, fontSize: 14, fontWeight: FontWeight.w700))),
      ),
      Divider(color: C.cardBorder, height: 1),
      ConstrainedBox(
        constraints:
            BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.4),
        child: ListView.separated(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: 8),
          itemCount: products.length,
          separatorBuilder: (_, __) => Divider(color: C.cardBorder, height: 1),
          itemBuilder: (_, i) {
            final p = products[i];
            final alreadyIn = billItems.any((b) => b.id == p['id']);
            return GestureDetector(
              onTap: alreadyIn
                  ? null
                  : () {
                      billItems.add(_BillItem(product: p));
                      Navigator.pop(context);
                      onAdded();
                    },
              child: Opacity(
                opacity: alreadyIn ? 0.4 : 1,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  child: Row(children: [
                    Text(p['emoji'] as String? ?? '📦',
                        style: const TextStyle(fontSize: 22)),
                    const SizedBox(width: 12),
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Text(p['name'] as String,
                              style: TextStyle(
                                  color: C.text,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500)),
                          Text('Stock: ${p['stock']}  ·  ${p['unit'] ?? 'pcs'}',
                              style: TextStyle(color: C.textSub, fontSize: 11)),
                        ])),
                    if (alreadyIn)
                      const Text('Added ✓',
                          style:
                              TextStyle(color: AppColors.green, fontSize: 11)),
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

// ─── Pay supplier dialog (unchanged) ─────────────────────────────────────────

void _showPaymentDialog(BuildContext context, SupplierModel supplier) {
  final ctrl = Get.find<SupplierController>();
  final amtCtrl = TextEditingController(
      text: supplier.balance > 0 ? supplier.balance.toStringAsFixed(0) : '');
  final refCtrl = TextEditingController();
  final notCtrl = TextEditingController();
  final method = 'Cash'.obs;

  showDialog(
      context: context,
      builder: (_) => Dialog(
            backgroundColor: Colors.transparent,
            child: Container(
              width: 420,
              decoration: BoxDecoration(
                  color: C.card,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: C.cardBorder)),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 18, 16, 16),
                  decoration: BoxDecoration(
                      border: Border(bottom: BorderSide(color: C.cardBorder))),
                  child: Row(children: [
                    Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                            color: AppColors.green.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(10)),
                        child: const Icon(Icons.payments_rounded,
                            color: AppColors.green, size: 18)),
                    const SizedBox(width: 10),
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Text('Pay Supplier',
                              style: TextStyle(
                                  color: C.text,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700)),
                          Text(supplier.name,
                              style: TextStyle(color: C.textSub, fontSize: 12)),
                        ])),
                    GestureDetector(
                        onTap: () => Get.back(),
                        child: Icon(Icons.close_rounded,
                            color: C.textSub, size: 20)),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          margin: const EdgeInsets.only(bottom: 14),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                              color: supplier.balance > 0
                                  ? AppColors.red.withOpacity(0.06)
                                  : AppColors.green.withOpacity(0.06),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                  color: supplier.balance > 0
                                      ? AppColors.red.withOpacity(0.2)
                                      : AppColors.green.withOpacity(0.2))),
                          child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                    supplier.balance > 0
                                        ? 'You Owe'
                                        : 'Your Credit',
                                    style: TextStyle(
                                        color: C.textSub, fontSize: 12)),
                                Text('Rs ${_fmt(supplier.balance.abs())}',
                                    style: TextStyle(
                                        color: supplier.balance > 0
                                            ? AppColors.red
                                            : AppColors.green,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700)),
                              ]),
                        ),
                        _dlgField('Amount (Rs) *', amtCtrl,
                            hint: '0',
                            keyboard: const TextInputType.numberWithOptions(
                                decimal: true),
                            formatters: [
                              FilteringTextInputFormatter.allow(
                                  RegExp(r'[\d.]'))
                            ],
                            autofocus: true),
                        const SizedBox(height: 14),
                        Text('Payment Method',
                            style: TextStyle(
                                color: C.textSub,
                                fontSize: 11,
                                fontWeight: FontWeight.w600)),
                        const SizedBox(height: 8),
                        Obx(() => Row(children: [
                              for (final m in [
                                ('Cash', '💵'),
                                ('Bank', '🏦'),
                                ('Cheque', '📝'),
                                ('Online', '📱')
                              ])
                                Expanded(
                                    child: GestureDetector(
                                  onTap: () => method.value = m.$1,
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 130),
                                    margin: const EdgeInsets.only(right: 6),
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 9),
                                    decoration: BoxDecoration(
                                      color: method.value == m.$1
                                          ? AppColors.green.withOpacity(0.12)
                                          : C.bg,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                          color: method.value == m.$1
                                              ? AppColors.green
                                              : C.cardBorder,
                                          width:
                                              method.value == m.$1 ? 1.5 : 1),
                                    ),
                                    child: Column(children: [
                                      Text(m.$2,
                                          style: const TextStyle(fontSize: 18)),
                                      const SizedBox(height: 3),
                                      Text(m.$1,
                                          style: TextStyle(
                                              color: method.value == m.$1
                                                  ? AppColors.green
                                                  : C.textSub,
                                              fontSize: 10,
                                              fontWeight: method.value == m.$1
                                                  ? FontWeight.w700
                                                  : FontWeight.w400)),
                                    ]),
                                  ),
                                )),
                            ])),
                        const SizedBox(height: 14),
                        _dlgField('Reference / Cheque No.', refCtrl,
                            hint: 'e.g. CHQ-12345'),
                        const SizedBox(height: 14),
                        _dlgField('Note (optional)', notCtrl,
                            hint: 'e.g. Partial payment'),
                        const SizedBox(height: 18),
                        GestureDetector(
                          onTap: () {
                            final amt = double.tryParse(amtCtrl.text) ?? 0;
                            if (amt <= 0) {
                              Get.snackbar('Required', 'Enter a valid amount',
                                  backgroundColor: C.card,
                                  colorText: AppColors.red);
                              return;
                            }
                            ctrl.recordPayment(
                                supplierId: supplier.id,
                                amount: amt,
                                paymentMethod: method.value,
                                reference: refCtrl.text.trim(),
                                note: notCtrl.text.trim());
                            Get.back();
                          },
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            decoration: BoxDecoration(
                                color: AppColors.green,
                                borderRadius: BorderRadius.circular(10)),
                            child: const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.check_circle_rounded,
                                      color: Colors.white, size: 18),
                                  SizedBox(width: 8),
                                  Text('Confirm Payment',
                                      style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700)),
                                ]),
                          ),
                        ),
                      ]),
                ),
              ]),
            ),
          ));
}

// ─── Add / Edit supplier dialog (unchanged) ───────────────────────────────────

void _showSupplierDialog(BuildContext context, {SupplierModel? supplier}) {
  showDialog(
      context: context, builder: (_) => _SupplierDialog(supplier: supplier));
}

class _SupplierDialog extends StatefulWidget {
  final SupplierModel? supplier;
  const _SupplierDialog({this.supplier});
  @override
  State<_SupplierDialog> createState() => _SupplierDialogState();
}

class _SupplierDialogState extends State<_SupplierDialog> {
  final ctrl = Get.find<SupplierController>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _companyCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _notesCtrl;
  bool _isActive = true;
  bool get _isEditing => widget.supplier != null;

  @override
  void initState() {
    super.initState();
    final s = widget.supplier;
    _nameCtrl = TextEditingController(text: s?.name ?? '');
    _phoneCtrl = TextEditingController(text: s?.phone ?? '');
    _companyCtrl = TextEditingController(text: s?.company ?? '');
    _addressCtrl = TextEditingController(text: s?.address ?? '');
    _notesCtrl = TextEditingController(text: s?.notes ?? '');
    _isActive = s?.isActive ?? true;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _companyCtrl.dispose();
    _addressCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  void _save() {
    if (_nameCtrl.text.trim().isEmpty) {
      Get.snackbar('Required', 'Name cannot be empty',
          backgroundColor: C.card, colorText: AppColors.red);
      return;
    }
    final now = DateTime.now();
    final s = SupplierModel(
      id: _isEditing ? widget.supplier!.id : ctrl.generateId(),
      name: _nameCtrl.text.trim(),
      phone: _phoneCtrl.text.trim(),
      company: _companyCtrl.text.trim(),
      address: _addressCtrl.text.trim(),
      notes: _notesCtrl.text.trim(),
      balance: widget.supplier?.balance ?? 0,
      totalBilled: widget.supplier?.totalBilled ?? 0,
      totalPaid: widget.supplier?.totalPaid ?? 0,
      isActive: _isActive,
      createdAt: widget.supplier?.createdAt ?? now,
      updatedAt: now,
    );
    _isEditing ? ctrl.updateSupplier(s) : ctrl.addSupplier(s);
    Get.back();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        width: 460,
        decoration: BoxDecoration(
            color: C.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: C.cardBorder)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            padding: const EdgeInsets.fromLTRB(20, 18, 16, 16),
            decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: C.cardBorder))),
            child: Row(children: [
              Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                      color: AppColors.primary.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(10)),
                  child: Center(
                      child: Icon(
                          _isEditing
                              ? Icons.edit_rounded
                              : Icons.add_business_rounded,
                          color: AppColors.primary,
                          size: 18))),
              const SizedBox(width: 10),
              Text(_isEditing ? 'Edit Supplier' : 'Add New Supplier',
                  style: TextStyle(
                      color: C.text,
                      fontSize: 16,
                      fontWeight: FontWeight.w700)),
              const Spacer(),
              GestureDetector(
                  onTap: () => Get.back(),
                  child: Icon(Icons.close_rounded, color: C.textSub, size: 20)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(children: [
              Row(children: [
                Expanded(
                    child: _formField('Supplier Name *', _nameCtrl,
                        hint: 'e.g. Ahmed Traders')),
                const SizedBox(width: 12),
                Expanded(
                    child: _formField('Phone', _phoneCtrl,
                        hint: '03XX-XXXXXXX', keyboard: TextInputType.phone)),
              ]),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(
                    child: _formField('Company / Brand', _companyCtrl,
                        hint: 'e.g. National Foods')),
                const SizedBox(width: 12),
                Expanded(
                    child: _formField('Address', _addressCtrl,
                        hint: 'Area, City')),
              ]),
              const SizedBox(height: 14),
              _formField('Notes', _notesCtrl,
                  hint: 'Internal notes about this supplier...'),
              const SizedBox(height: 14),
              GestureDetector(
                onTap: () => setState(() => _isActive = !_isActive),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  decoration: BoxDecoration(
                      color: C.bg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: C.cardBorder)),
                  child: Row(children: [
                    Icon(
                        _isActive
                            ? Icons.check_circle_rounded
                            : Icons.cancel_rounded,
                        size: 16,
                        color: _isActive ? AppColors.green : C.textMuted),
                    const SizedBox(width: 10),
                    Text('Active Supplier',
                        style: TextStyle(
                            color: C.text,
                            fontSize: 13,
                            fontWeight: FontWeight.w500)),
                    const Spacer(),
                    Switch(
                        value: _isActive,
                        onChanged: (v) => setState(() => _isActive = v),
                        activeColor: AppColors.green,
                        inactiveTrackColor: C.cardBorder),
                  ]),
                ),
              ),
            ]),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            decoration: BoxDecoration(
                border: Border(top: BorderSide(color: C.cardBorder))),
            child: Row(children: [
              if (_isEditing) ...[
                GestureDetector(
                  onTap: () {
                    ctrl.deleteSupplier(widget.supplier!.id);
                    Get.back();
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    margin: const EdgeInsets.only(right: 10),
                    decoration: BoxDecoration(
                        color: AppColors.red.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(10),
                        border:
                            Border.all(color: AppColors.red.withOpacity(0.3))),
                    child: Row(children: [
                      Icon(Icons.delete_outline_rounded,
                          color: AppColors.red, size: 15),
                      const SizedBox(width: 6),
                      Text('Delete',
                          style: TextStyle(
                              color: AppColors.red,
                              fontWeight: FontWeight.w600,
                              fontSize: 13)),
                    ]),
                  ),
                ),
              ],
              Expanded(
                  child: GestureDetector(
                onTap: _save,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(10)),
                  child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.check_rounded,
                            color: Colors.white, size: 16),
                        const SizedBox(width: 7),
                        Text(_isEditing ? 'Save Changes' : 'Add Supplier',
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 14)),
                      ]),
                ),
              )),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _formField(String label, TextEditingController c,
          {String hint = '', TextInputType keyboard = TextInputType.text}) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label,
            style: TextStyle(
                color: C.textSub, fontSize: 11, fontWeight: FontWeight.w600)),
        const SizedBox(height: 5),
        TextField(
          controller: c,
          keyboardType: keyboard,
          style: TextStyle(color: C.text, fontSize: 13),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: C.textMuted, fontSize: 13),
            filled: true,
            fillColor: C.bg,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: C.cardBorder)),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: C.cardBorder)),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide:
                    const BorderSide(color: AppColors.primary, width: 1.5)),
          ),
        ),
      ]);
}

// ─── Link product dialog (unchanged) ─────────────────────────────────────────

Future<void> _showLinkProductDialog(
    BuildContext context, SupplierModel supplier) async {
  final ctrl = Get.find<SupplierController>();
  final allProducts = await DatabaseHelper.instance.database.then((db) =>
      db.query('products', where: 'is_active = 1', orderBy: 'name ASC'));
  final linked = await ctrl.getProductsForSupplier(supplier.id);
  final linkedIds = linked.map((p) => p['id'] as String).toSet();

  if (!context.mounted) return;

  final costCtrl = TextEditingController();
  String? selectedId;
  bool isPrimary = false;

  await showDialog(
    context: context,
    builder: (_) => StatefulBuilder(
        builder: (ctx, setS) => Dialog(
              backgroundColor: Colors.transparent,
              child: Container(
                width: 420,
                decoration: BoxDecoration(
                    color: C.card,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: C.cardBorder)),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Container(
                    padding: const EdgeInsets.fromLTRB(18, 16, 14, 14),
                    decoration: BoxDecoration(
                        border:
                            Border(bottom: BorderSide(color: C.cardBorder))),
                    child: Row(children: [
                      const Icon(Icons.link_rounded,
                          color: AppColors.primary, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                          child: Text('Link Product — ${supplier.name}',
                              style: TextStyle(
                                  color: C.text,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700))),
                      GestureDetector(
                          onTap: () => Get.back(),
                          child: Icon(Icons.close_rounded,
                              color: C.textSub, size: 18)),
                    ]),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Select Product',
                              style: TextStyle(
                                  color: C.textSub,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600)),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                                color: C.bg,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: C.cardBorder)),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                isExpanded: true,
                                value: selectedId,
                                dropdownColor: C.card,
                                hint: Text('Choose a product...',
                                    style: TextStyle(
                                        color: C.textMuted, fontSize: 13)),
                                style: TextStyle(color: C.text, fontSize: 13),
                                items: allProducts.map((p) {
                                  final id = p['id'] as String;
                                  final name = p['name'] as String;
                                  final emoji = p['emoji'] as String? ?? '📦';
                                  final isLinked = linkedIds.contains(id);
                                  return DropdownMenuItem<String>(
                                      value: id,
                                      child: Row(children: [
                                        Text(emoji),
                                        const SizedBox(width: 8),
                                        Expanded(
                                            child: Text(name,
                                                overflow:
                                                    TextOverflow.ellipsis)),
                                        if (isLinked)
                                          const Text(' ✓',
                                              style: TextStyle(
                                                  color: AppColors.green,
                                                  fontSize: 11)),
                                      ]));
                                }).toList(),
                                onChanged: (v) => setS(() => selectedId = v),
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          _dlgField(
                              'Cost Price from this Supplier (Rs)', costCtrl,
                              hint: '0',
                              keyboard: const TextInputType.numberWithOptions(
                                  decimal: true),
                              formatters: [
                                FilteringTextInputFormatter.allow(
                                    RegExp(r'[\d.]'))
                              ]),
                          const SizedBox(height: 12),
                          GestureDetector(
                            onTap: () => setS(() => isPrimary = !isPrimary),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 10),
                              decoration: BoxDecoration(
                                color: isPrimary
                                    ? AppColors.primary.withOpacity(0.06)
                                    : C.bg,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                    color: isPrimary
                                        ? AppColors.primary.withOpacity(0.3)
                                        : C.cardBorder),
                              ),
                              child: Row(children: [
                                Icon(
                                    isPrimary
                                        ? Icons.star_rounded
                                        : Icons.star_outline_rounded,
                                    color: isPrimary
                                        ? AppColors.primary
                                        : C.textSub,
                                    size: 16),
                                const SizedBox(width: 8),
                                Expanded(
                                    child: Text(
                                        'Set as Primary Supplier for this product',
                                        style: TextStyle(
                                            color: C.textSub, fontSize: 12))),
                                Switch(
                                    value: isPrimary,
                                    onChanged: (v) => setS(() => isPrimary = v),
                                    activeColor: AppColors.primary,
                                    inactiveTrackColor: C.cardBorder),
                              ]),
                            ),
                          ),
                          const SizedBox(height: 16),
                          GestureDetector(
                            onTap: selectedId == null
                                ? null
                                : () async {
                                    final cost =
                                        double.tryParse(costCtrl.text) ?? 0;
                                    await ctrl.linkProduct(
                                        productId: selectedId!,
                                        supplierId: supplier.id,
                                        costPrice: cost,
                                        isPrimary: isPrimary);
                                    Get.back();
                                  },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 150),
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              decoration: BoxDecoration(
                                color: selectedId != null
                                    ? AppColors.primary
                                    : C.card,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.link_rounded,
                                        color: selectedId != null
                                            ? Colors.white
                                            : C.textMuted,
                                        size: 16),
                                    const SizedBox(width: 8),
                                    Text('Link Product',
                                        style: TextStyle(
                                            color: selectedId != null
                                                ? Colors.white
                                                : C.textMuted,
                                            fontSize: 14,
                                            fontWeight: FontWeight.w700)),
                                  ]),
                            ),
                          ),
                        ]),
                  ),
                ]),
              ),
            )),
  );
}

// ─── Shared helpers ───────────────────────────────────────────────────────────

Widget _dlgField(
  String label,
  TextEditingController c, {
  String hint = '',
  TextInputType keyboard = TextInputType.text,
  List<TextInputFormatter>? formatters,
  bool autofocus = false,
}) =>
    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label,
          style: TextStyle(
              color: C.textSub, fontSize: 11, fontWeight: FontWeight.w600)),
      const SizedBox(height: 6),
      TextField(
        controller: c,
        keyboardType: keyboard,
        inputFormatters: formatters,
        autofocus: autofocus,
        style: TextStyle(color: C.text, fontSize: 14),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(color: C.textMuted, fontSize: 14),
          filled: true,
          fillColor: C.bg,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: C.cardBorder)),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: C.cardBorder)),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide:
                  const BorderSide(color: AppColors.primary, width: 1.5)),
        ),
      ),
    ]);

Widget _quickPayBtn(String label, double amount, TextEditingController ctrl,
        StateSetter setS) =>
    GestureDetector(
      onTap: () {
        ctrl.text = amount.toStringAsFixed(0);
        setS(() {});
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.green.withOpacity(0.08),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: AppColors.green.withOpacity(0.3)),
        ),
        child: Text(label,
            style: const TextStyle(
                color: AppColors.green,
                fontSize: 11,
                fontWeight: FontWeight.w500)),
      ),
    );

String _fmt(double v) {
  if (v >= 1000)
    return '${v ~/ 1000},${(v % 1000).toStringAsFixed(0).padLeft(3, '0')}';
  return v.toStringAsFixed(0);
}
