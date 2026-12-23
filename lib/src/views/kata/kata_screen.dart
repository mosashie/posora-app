import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:posora/src/controllers/customer_controller.dart';
import 'package:posora/src/models/app_models.dart'; // ← NEW: SaleItemModel + fmtQty
import 'package:posora/src/theme/ai_app_theme.dart';
import 'package:posora/src/utils/recipe_services.dart';

// ═══════════════════════════════════════════════════════════════════════════════
//  KataScreen
// ═══════════════════════════════════════════════════════════════════════════════

class KataScreen extends StatelessWidget {
  const KataScreen({super.key});

  @override
  Widget build(BuildContext context) {
    Get.find<CustomerController>();
    return Container(
      color: C.bg,
      child: Row(children: [
        SizedBox(width: 360, child: _KataListPanel()),
        Expanded(child: _KataDetailPanel()),
      ]),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  LEFT — list
// ═══════════════════════════════════════════════════════════════════════════════

class _KataListPanel extends StatelessWidget {
  _KataListPanel();

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<CustomerController>();

    return Container(
      decoration: BoxDecoration(
        color: C.sidebar,
        border: Border(right: BorderSide(color: C.cardBorder)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Header
        Container(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
          decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: C.cardBorder))),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Kata (Credit)',
                style: TextStyle(
                    color: C.text, fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            // Summary tiles — outstanding + credit + customers
            Obx(() {
              final debtCustomers =
                  ctrl.customers.where((c) => c.kataBalance > 0).toList();
              final creditCustomers =
                  ctrl.customers.where((c) => c.kataBalance < 0).toList();
              final totalDebt =
                  debtCustomers.fold<double>(0, (s, c) => s + c.debtAmount);
              final totalCredit =
                  creditCustomers.fold<double>(0, (s, c) => s + c.creditAmount);
              return Column(children: [
                Row(children: [
                  _summaryTile(
                      label: 'Outstanding',
                      value: 'Rs ${_fmt(totalDebt)}',
                      color: AppColors.red),
                  const SizedBox(width: 8),
                  _summaryTile(
                      label: 'Customers',
                      value: '${debtCustomers.length}',
                      color: AppColors.orange),
                ]),
                if (totalCredit > 0) ...[
                  const SizedBox(height: 8),
                  _summaryTile(
                    label: 'Store Owes (Credit)',
                    value: 'Rs ${_fmt(totalCredit)}',
                    color: AppColors.green,
                    wide: true,
                  ),
                ],
              ]);
            }),
            const SizedBox(height: 12),
            // Search
            TextField(
              controller: ctrl.searchController,
              onChanged: (v) => ctrl.searchQuery.value = v,
              style: TextStyle(color: C.text, fontSize: 13),
              decoration: InputDecoration(
                hintText: 'Search by name or phone...',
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

        // Sort tabs + filter
        Obx(() => Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(children: [
                _sortTab(ctrl, 'Balance', 'Balance'),
                const SizedBox(width: 6),
                _sortTab(ctrl, 'Recent', 'Recent'),
                const SizedBox(width: 6),
                _sortTab(ctrl, 'Name', 'Name'),
                const Spacer(),
                // Show credit customers toggle
                GestureDetector(
                  onTap: () => ctrl.filterStatus.value =
                      ctrl.filterStatus.value == 'Credit' ? 'All' : 'Credit',
                  child: Obx(() => AnimatedContainer(
                        duration: const Duration(milliseconds: 130),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: ctrl.filterStatus.value == 'Credit'
                              ? AppColors.green.withOpacity(0.15)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                              color: ctrl.filterStatus.value == 'Credit'
                                  ? AppColors.green
                                  : C.cardBorder),
                        ),
                        child: Text('💚 Credit',
                            style: TextStyle(
                                color: ctrl.filterStatus.value == 'Credit'
                                    ? AppColors.green
                                    : C.textMuted,
                                fontSize: 11,
                                fontWeight: ctrl.filterStatus.value == 'Credit'
                                    ? FontWeight.w600
                                    : FontWeight.w400)),
                      )),
                ),
              ]),
            )),

        // List
        Expanded(
          child: Obx(() {
            // Show kata debtors + credit customers depending on filter
            List<CustomerModel> list;
            if (ctrl.filterStatus.value == 'Credit') {
              list = ctrl.customers.where((c) => c.kataBalance < 0).toList();
            } else {
              list = ctrl.customers.where((c) => c.kataBalance != 0).toList();
            }

            if (ctrl.searchQuery.value.isNotEmpty) {
              final q = ctrl.searchQuery.value.toLowerCase();
              list = list
                  .where((c) =>
                      c.name.toLowerCase().contains(q) || c.phone.contains(q))
                  .toList();
            }

            switch (ctrl.sortBy.value) {
              case 'Balance':
                list.sort((a, b) =>
                    b.kataBalance.abs().compareTo(a.kataBalance.abs()));
                break;
              case 'Recent':
                list.sort((a, b) {
                  final aD = a.lastVisit ?? DateTime(2000);
                  final bD = b.lastVisit ?? DateTime(2000);
                  return bD.compareTo(aD);
                });
                break;
              default:
                list.sort((a, b) => a.name.compareTo(b.name));
            }

            if (list.isEmpty) {
              return Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text('🎉', style: TextStyle(fontSize: 40)),
                const SizedBox(height: 10),
                Text('All clear!',
                    style: TextStyle(
                        color: C.text,
                        fontSize: 15,
                        fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Text('No outstanding kata',
                    style: TextStyle(color: C.textSub, fontSize: 12)),
              ]));
            }

            return ListView.separated(
              padding: const EdgeInsets.only(bottom: 16),
              itemCount: list.length,
              separatorBuilder: (_, __) =>
                  Divider(color: C.cardBorder, height: 1),
              itemBuilder: (_, i) => _KataListTile(customer: list[i]),
            );
          }),
        ),
      ]),
    );
  }

  Widget _summaryTile(
      {required String label,
      required String value,
      required Color color,
      bool wide = false}) {
    return wide
        ? Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: color.withOpacity(0.08),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: color.withOpacity(0.25)),
            ),
            child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(label,
                      style: TextStyle(
                          color: color.withOpacity(0.8),
                          fontSize: 10,
                          fontWeight: FontWeight.w600)),
                  Text(value,
                      style: TextStyle(
                          color: color,
                          fontSize: 14,
                          fontWeight: FontWeight.w800)),
                ]),
          )
        : Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: color.withOpacity(0.08),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: color.withOpacity(0.25)),
              ),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label,
                        style: TextStyle(
                            color: color.withOpacity(0.8),
                            fontSize: 10,
                            fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text(value,
                        style: TextStyle(
                            color: color,
                            fontSize: 16,
                            fontWeight: FontWeight.w800)),
                  ]),
            ),
          );
  }

  Widget _sortTab(CustomerController ctrl, String value, String label) {
    final isActive = ctrl.sortBy.value == value;
    return GestureDetector(
      onTap: () => ctrl.sortBy.value = value,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: isActive
              ? AppColors.primary.withOpacity(0.15)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
              color: isActive
                  ? AppColors.primary.withOpacity(0.4)
                  : Colors.transparent),
        ),
        child: Text(label,
            style: TextStyle(
                color: isActive ? AppColors.primary : C.textMuted,
                fontSize: 11,
                fontWeight: isActive ? FontWeight.w600 : FontWeight.w400)),
      ),
    );
  }
}

// ─── Kata list tile ───────────────────────────────────────────────────────────

class _KataListTile extends StatelessWidget {
  final Customer customer;
  _KataListTile({required this.customer});

  int get _daysDue {
    final lv = customer.lastVisit;
    if (lv == null) return 0;
    return DateTime.now().difference(lv).inDays;
  }

  Color get _urgencyColor {
    if (customer.hasCredit) return AppColors.green;
    if (_daysDue > 30) return AppColors.red;
    if (_daysDue > 14) return AppColors.orange;
    return AppColors.primary;
  }

  String get _urgencyLabel {
    if (customer.hasCredit) return 'Credit';
    if (_daysDue > 30) return 'Overdue';
    if (_daysDue > 14) return 'Due Soon';
    return 'Recent';
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<CustomerController>();
    final isSelected = ctrl.selectedCustomer.value?.id == customer.id;
    final isCredit = customer.hasCredit;

    return GestureDetector(
      onTap: () => ctrl.openDetail(customer),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        color: isSelected
            ? AppColors.primary.withOpacity(0.08)
            : Colors.transparent,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(children: [
          Stack(children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: _urgencyColor.withOpacity(0.12),
                shape: BoxShape.circle,
                border: Border.all(
                    color: _urgencyColor.withOpacity(isSelected ? 0.8 : 0.3),
                    width: isSelected ? 2 : 1.5),
              ),
              child: Center(
                  child: Text(customer.initials,
                      style: TextStyle(
                          color: _urgencyColor,
                          fontSize: 13,
                          fontWeight: FontWeight.w700))),
            ),
            Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                        color: _urgencyColor,
                        shape: BoxShape.circle,
                        border: Border.all(color: C.sidebar, width: 2)))),
          ]),
          const SizedBox(width: 12),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(customer.name,
                    style: TextStyle(
                        color: C.text,
                        fontSize: 13,
                        fontWeight: FontWeight.w600),
                    overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Row(children: [
                  Text(customer.phone,
                      style: TextStyle(color: C.textSub, fontSize: 11)),
                  const SizedBox(width: 6),
                  if (!isCredit)
                    Text('· ${_daysDue}d',
                        style: TextStyle(
                            color: _urgencyColor,
                            fontSize: 11,
                            fontWeight: FontWeight.w600)),
                ]),
                // Kata limit bar
                if (customer.kataLimit > 0 && !isCredit) ...[
                  const SizedBox(height: 4),
                  _KataLimitBar(customer: customer),
                ],
              ])),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            // Balance — green if credit, red if debt
            Text(
              isCredit
                  ? '+ Rs ${_fmt(customer.creditAmount)}'
                  : 'Rs ${_fmt(customer.debtAmount)}',
              style: TextStyle(
                  color: isCredit ? AppColors.green : AppColors.red,
                  fontSize: 13,
                  fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 3),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: _urgencyColor.withOpacity(0.12),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(_urgencyLabel,
                  style: TextStyle(
                      color: _urgencyColor,
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.4)),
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

// ─── Kata limit progress bar ──────────────────────────────────────────────────

class _KataLimitBar extends StatelessWidget {
  final CustomerModel customer;
  _KataLimitBar({required this.customer});

  @override
  Widget build(BuildContext context) {
    final used = customer.debtAmount;
    final limit = customer.kataLimit;
    final fraction = (used / limit).clamp(0.0, 1.0);
    final Color barColor;
    if (fraction >= 1.0)
      barColor = AppColors.red;
    else if (fraction >= 0.75)
      barColor = AppColors.orange;
    else
      barColor = AppColors.primary;

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: LinearProgressIndicator(
          value: fraction,
          minHeight: 4,
          backgroundColor: C.cardBorder,
          valueColor: AlwaysStoppedAnimation(barColor),
        ),
      ),
      const SizedBox(height: 2),
      Text('Rs ${_fmt(used)} / Rs ${_fmt(limit)}',
          style: TextStyle(color: barColor, fontSize: 9)),
    ]);
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  RIGHT — detail panel
// ═══════════════════════════════════════════════════════════════════════════════

class _KataDetailPanel extends StatelessWidget {
  const _KataDetailPanel();

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<CustomerController>();
    return Obx(() {
      final customer = ctrl.selectedCustomer.value;
      if (customer == null) return _EmptyDetailState();
      final fresh =
          ctrl.customers.firstWhereOrNull((c) => c.id == customer.id) ??
              customer;
      return _CustomerDetail(customer: fresh);
    });
  }
}

class _EmptyDetailState extends StatelessWidget {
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
                  child: Text('📒', style: TextStyle(fontSize: 32)))),
          const SizedBox(height: 16),
          Text('Select a customer',
              style: TextStyle(
                  color: C.text, fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text(
              'Tap any name on the left to view\ntransaction history and record payments',
              textAlign: TextAlign.center,
              style: TextStyle(color: C.textSub, fontSize: 13)),
        ]),
      );
}

class _CustomerDetail extends StatelessWidget {
  final Customer customer;
  _CustomerDetail({required this.customer});

  @override
  Widget build(BuildContext context) => Column(children: [
        _DetailHeader(customer: customer),
        Divider(color: C.cardBorder, height: 1),
        // Show credit banner OR payment bar
        if (customer.hasCredit)
          _CreditBanner(customer: customer)
        else if (customer.kataBalance > 0)
          _PaymentBar(customer: customer),
        Expanded(child: _TransactionHistory(customer: customer)),
      ]);
}

// ─── Credit banner — shown when store owes customer ──────────────────────────

class _CreditBanner extends StatelessWidget {
  final Customer customer;
  _CreditBanner({required this.customer});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 14, 20, 4),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.green.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.green.withOpacity(0.3)),
      ),
      child: Row(children: [
        const Text('💚', style: TextStyle(fontSize: 22)),
        const SizedBox(width: 12),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Store Credit',
              style: TextStyle(
                  color: AppColors.green,
                  fontSize: 13,
                  fontWeight: FontWeight.w700)),
          Text(
              'Rs ${_fmt(customer.creditAmount)} will be deducted from ${customer.name}\'s next purchase',
              style: TextStyle(color: C.textSub, fontSize: 11)),
        ])),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('Rs ${_fmt(customer.creditAmount)}',
              style: const TextStyle(
                  color: AppColors.green,
                  fontSize: 18,
                  fontWeight: FontWeight.w800)),
          // Statement print
          GestureDetector(
            onTap: () => _showStatementPrint(context, customer),
            child: Container(
              margin: const EdgeInsets.only(top: 6),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.1),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: AppColors.primary.withOpacity(0.3)),
              ),
              child: const Row(children: [
                Icon(Icons.summarize_rounded,
                    color: AppColors.primary, size: 12),
                SizedBox(width: 4),
                Text('Statement',
                    style: TextStyle(
                        color: AppColors.primary,
                        fontSize: 10,
                        fontWeight: FontWeight.w600)),
              ]),
            ),
          ),
        ]),
      ]),
    );
  }
}

// ─── Detail header ────────────────────────────────────────────────────────────

class _DetailHeader extends StatelessWidget {
  final Customer customer;
  _DetailHeader({required this.customer});

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<CustomerController>();

    return Container(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 18),
      color: C.bg,
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: AppColors.primary.withOpacity(0.15),
            shape: BoxShape.circle,
            border:
                Border.all(color: AppColors.primary.withOpacity(0.3), width: 2),
          ),
          child: Center(
              child: Text(customer.initials,
                  style: const TextStyle(
                      color: AppColors.primary,
                      fontSize: 18,
                      fontWeight: FontWeight.w700))),
        ),
        const SizedBox(width: 14),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(customer.name,
              style: TextStyle(
                  color: C.text, fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 3),
          Text(customer.phone,
              style: TextStyle(color: C.textSub, fontSize: 13)),
          if (customer.address.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(customer.address,
                style: TextStyle(color: C.textMuted, fontSize: 12)),
          ],
          const SizedBox(height: 10),
          Row(children: [
            // Balance chip — green for credit, red for debt
            _statChip(
              icon: customer.hasCredit
                  ? Icons.add_circle_rounded
                  : Icons.warning_amber_rounded,
              label: customer.hasCredit
                  ? 'Credit: Rs ${_fmt(customer.creditAmount)}'
                  : 'Kata: Rs ${_fmt(customer.debtAmount)}',
              color: customer.hasCredit ? AppColors.green : AppColors.red,
            ),
            const SizedBox(width: 8),
            // Kata limit chip
            if (customer.kataLimit > 0) ...[
              _statChip(
                icon: Icons.lock_rounded,
                label: 'Limit: Rs ${_fmt(customer.kataLimit)}',
                color: AppColors.orange,
              ),
              const SizedBox(width: 8),
            ],
            _statChip(
                icon: Icons.shopping_bag_rounded,
                label: 'Spent: Rs ${_fmt(customer.totalSpent)}',
                color: AppColors.primary),
            const SizedBox(width: 8),
            _statChip(
                icon: Icons.storefront_rounded,
                label: '${customer.totalVisits} visits',
                color: C.textSub),
          ]),
        ])),
        // Edit limit + close
        Column(children: [
          GestureDetector(
            onTap: () => _showLimitDialog(context, customer, ctrl),
            child: Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.orange.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.orange.withOpacity(0.3)),
              ),
              child: const Row(children: [
                Icon(Icons.lock_rounded, color: AppColors.orange, size: 13),
                SizedBox(width: 5),
                Text('Set Limit',
                    style: TextStyle(
                        color: AppColors.orange,
                        fontSize: 11,
                        fontWeight: FontWeight.w600)),
              ]),
            ),
          ),
          GestureDetector(
            onTap: () => ctrl.selectedCustomer.value = null,
            child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                    color: C.card,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: C.cardBorder)),
                child: Icon(Icons.close_rounded, color: C.textSub, size: 16)),
          ),
        ]),
      ]),
    );
  }

  Widget _statChip(
          {required IconData icon,
          required String label,
          required Color color}) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: color.withOpacity(0.2)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 5),
          Text(label,
              style: TextStyle(
                  color: color, fontSize: 11, fontWeight: FontWeight.w600)),
        ]),
      );
}

// ─── Set kata limit dialog ────────────────────────────────────────────────────

void _showLimitDialog(
    BuildContext context, CustomerModel customer, CustomerController ctrl) {
  final limitCtrl = TextEditingController(
      text:
          customer.kataLimit > 0 ? customer.kataLimit.toStringAsFixed(0) : '');

  showDialog(
    context: context,
    builder: (_) => Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        width: 340,
        decoration: BoxDecoration(
            color: C.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: C.cardBorder)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            padding: const EdgeInsets.fromLTRB(18, 16, 14, 14),
            decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: C.cardBorder))),
            child: Row(children: [
              const Icon(Icons.lock_rounded, color: AppColors.orange, size: 18),
              const SizedBox(width: 8),
              Text('Kata Limit — ${customer.name}',
                  style: TextStyle(
                      color: C.text,
                      fontSize: 14,
                      fontWeight: FontWeight.w700)),
              const Spacer(),
              GestureDetector(
                  onTap: () => Get.back(),
                  child: Icon(Icons.close_rounded, color: C.textSub, size: 18)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                  'Current: ${customer.kataLimit > 0 ? 'Rs ${_fmt(customer.kataLimit)}' : 'No limit'}',
                  style: TextStyle(color: C.textSub, fontSize: 12)),
              Text('Current Balance: Rs ${_fmt(customer.debtAmount)}',
                  style: TextStyle(
                      color: customer.debtAmount > 0
                          ? AppColors.red
                          : AppColors.green,
                      fontSize: 12)),
              const SizedBox(height: 12),
              Text('New Limit (Rs)',
                  style: TextStyle(
                      color: C.textSub,
                      fontSize: 11,
                      fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              TextField(
                controller: limitCtrl,
                autofocus: true,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[\d.]'))
                ],
                style: TextStyle(
                    color: C.text, fontSize: 18, fontWeight: FontWeight.w700),
                decoration: InputDecoration(
                  hintText: '0 = no limit',
                  hintStyle: TextStyle(color: C.textMuted, fontSize: 14),
                  prefixText: 'Rs  ',
                  prefixStyle: TextStyle(color: C.textSub, fontSize: 15),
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
                      borderSide: const BorderSide(
                          color: AppColors.orange, width: 1.5)),
                ),
              ),
              const SizedBox(height: 6),
              Text('Enter 0 to remove limit (unlimited kata).',
                  style: TextStyle(color: C.textMuted, fontSize: 10)),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(
                    child: GestureDetector(
                  onTap: () {
                    ctrl.updateKataLimit(customer.id, 0);
                    Get.back();
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    margin: const EdgeInsets.only(right: 8),
                    decoration: BoxDecoration(
                        color: C.bg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: C.cardBorder)),
                    child: Text('Remove Limit',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: C.textSub,
                            fontSize: 12,
                            fontWeight: FontWeight.w600)),
                  ),
                )),
                Expanded(
                    flex: 2,
                    child: GestureDetector(
                      onTap: () {
                        final val = double.tryParse(limitCtrl.text) ?? 0;
                        ctrl.updateKataLimit(customer.id, val);
                        Get.back();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        decoration: BoxDecoration(
                            color: AppColors.orange,
                            borderRadius: BorderRadius.circular(10)),
                        child: const Text('Set Limit',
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

// ─── Payment bar ──────────────────────────────────────────────────────────────

class _PaymentBar extends StatelessWidget {
  final Customer customer;
  _PaymentBar({required this.customer});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 14, 20, 4),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: C.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: C.cardBorder),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.payments_rounded, color: AppColors.green, size: 15),
          const SizedBox(width: 7),
          Text('Record Payment',
              style: TextStyle(
                  color: C.text, fontSize: 13, fontWeight: FontWeight.w700)),
          const Spacer(),
          GestureDetector(
            onTap: () => _showStatementPrint(context, customer),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              margin: const EdgeInsets.only(right: 8),
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.1),
                borderRadius: BorderRadius.circular(7),
                border: Border.all(color: AppColors.primary.withOpacity(0.3)),
              ),
              child: const Row(children: [
                Icon(Icons.summarize_rounded,
                    color: AppColors.primary, size: 13),
                SizedBox(width: 4),
                Text('Statement',
                    style: TextStyle(
                        color: AppColors.primary,
                        fontSize: 10,
                        fontWeight: FontWeight.w600)),
              ]),
            ),
          ),
          Text('Due: Rs ${_fmt(customer.kataBalance)}',
              style: const TextStyle(
                  color: AppColors.red,
                  fontSize: 12,
                  fontWeight: FontWeight.w600)),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          _quickAmt(context, customer, customer.kataBalance, 'Full'),
          const SizedBox(width: 6),
          _quickAmt(context, customer,
              (customer.kataBalance / 2).roundToDouble(), 'Half'),
          const SizedBox(width: 6),
          _quickAmt(context, customer, 1000, 'Rs 1,000'),
          const SizedBox(width: 6),
          _quickAmt(context, customer, 5000, 'Rs 5,000'),
          const Spacer(),
          GestureDetector(
            onTap: () => _showPaymentModal(context, customer),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                  color: AppColors.green,
                  borderRadius: BorderRadius.circular(8)),
              child: const Row(children: [
                Icon(Icons.add_rounded, color: Colors.white, size: 14),
                SizedBox(width: 5),
                Text('Custom',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600)),
              ]),
            ),
          ),
        ]),
      ]),
    );
  }

  Widget _quickAmt(
      BuildContext context, Customer customer, double amount, String label) {
    if (amount <= 0) return const SizedBox.shrink();
    return GestureDetector(
      onTap: () => _showPaymentModal(context, customer, prefillAmount: amount),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
            color: C.bg,
            borderRadius: BorderRadius.circular(7),
            border: Border.all(color: C.cardBorder)),
        child: Text(label,
            style: TextStyle(
                color: C.textSub, fontSize: 11, fontWeight: FontWeight.w500)),
      ),
    );
  }
}

// ─── Transaction history ──────────────────────────────────────────────────────

class _TransactionHistory extends StatelessWidget {
  final Customer customer;
  _TransactionHistory({required this.customer});

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<CustomerController>();
    return FutureBuilder<List<KataPaymentModel>>(
      future: ctrl.loadTransactions(customer.id),
      builder: (context, snapshot) {
        final txns = snapshot.data ?? [];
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
            child: Row(children: [
              Text('Transaction History  (${txns.length})',
                  style: TextStyle(
                      color: C.textSub,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.5)),
              const Spacer(),
              // ← NEW: hint that sale rows can be opened
              Text('Tap a sale to see items',
                  style: TextStyle(color: C.textMuted, fontSize: 10)),
            ]),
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

// ═══════════════════════════════════════════════════════════════════════════════
//  CHANGED: Transaction card — now expands to show the items of the sale
// ═══════════════════════════════════════════════════════════════════════════════

class _TxnCard extends StatefulWidget {
  final KataPaymentModel txn;
  const _TxnCard({required this.txn});
  @override
  State<_TxnCard> createState() => _TxnCardState();
}

class _TxnCardState extends State<_TxnCard> {
  bool _expanded = false;
  bool _loading = false;
  List<SaleItemModel>? _items;

  KataPaymentModel get txn => widget.txn;

  // Only kata/sale rows link to a sale — payments don't
  bool get _hasSale => txn.saleId != null && txn.saleId!.isNotEmpty;

  static const _colors = {
    TransactionType.sale: Color(0xFF4F6EF7),
    TransactionType.payment: Color(0xFF00C896),
    TransactionType.kata: Color(0xFFFF8C42),
    TransactionType.refund: Color(0xFFFF4D6A),
  };
  static const _icons = {
    TransactionType.sale: Icons.shopping_cart_rounded,
    TransactionType.payment: Icons.payments_rounded,
    TransactionType.kata: Icons.book_rounded,
    TransactionType.refund: Icons.undo_rounded,
  };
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

  String get _typeLabel {
    switch (txn.type) {
      case TransactionType.sale:
        return 'Sale';
      case TransactionType.payment:
        return 'Payment';
      case TransactionType.kata:
        return 'Kata (Credit)';
      case TransactionType.refund:
        return 'Refund';
    }
  }

  // Load the sale_items rows the first time the card is opened
  Future<void> _toggle() async {
    if (!_hasSale) return;
    if (_expanded) {
      setState(() => _expanded = false);
      return;
    }
    setState(() => _expanded = true);
    if (_items != null || _loading) return;
    setState(() => _loading = true);
    final list =
        await Get.find<CustomerController>().loadSaleItems(txn.saleId!);
    if (mounted) {
      setState(() {
        _items = list;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _colors[txn.type] ?? AppColors.primary;
    final icon = _icons[txn.type] ?? Icons.receipt_rounded;
    final isPayment = txn.type == TransactionType.payment;

    return Container(
      decoration: BoxDecoration(
        color: C.card,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
            color:
                isPayment ? AppColors.green.withOpacity(0.25) : C.cardBorder),
      ),
      child: Column(children: [
        // ── Main row — tappable when the txn came from a sale ────────────
        GestureDetector(
          onTap: _hasSale ? _toggle : null,
          behavior: HitTestBehavior.opaque,
          child: Padding(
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
                        child: Text(_typeLabel,
                            style: TextStyle(
                                color: color,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.3)),
                      ),
                      // ← CHANGED: raw sale UUID replaced with an items chip
                      if (_hasSale) ...[
                        const SizedBox(width: 7),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                              color: AppColors.primary.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(4)),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            const Icon(Icons.inventory_2_rounded,
                                size: 9, color: AppColors.primary),
                            const SizedBox(width: 3),
                            Text(
                                _items == null
                                    ? 'Items'
                                    : '${_items!.length} item${_items!.length == 1 ? '' : 's'}',
                                style: const TextStyle(
                                    color: AppColors.primary,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w600)),
                          ]),
                        ),
                      ],
                    ]),
                    const SizedBox(height: 3),
                    Text(
                        '${txn.createdAt.day} ${_months[txn.createdAt.month - 1]} ${txn.createdAt.year}  ·  ${txn.paymentMethod}',
                        style: TextStyle(color: C.textSub, fontSize: 11)),
                  ])),
              Text(
                // kata raises the due (+), payment lowers it (-)
                '${isPayment ? '-' : '+'} Rs ${_fmtAmt(txn.amount)}',
                style: TextStyle(
                    color: isPayment ? AppColors.green : C.text,
                    fontSize: 14,
                    fontWeight: FontWeight.w700),
              ),
              // ← NEW: expand chevron
              if (_hasSale)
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

        // ── NEW: item breakdown ──────────────────────────────────────────
        if (_expanded) ...[
          Divider(color: C.cardBorder.withOpacity(0.5), height: 1),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: AppColors.primary)),
            )
          else if (_items == null || _items!.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Text('No item details saved for this sale',
                  style: TextStyle(color: C.textMuted, fontSize: 11)),
            )
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              child: Column(children: [
                // Column header
                Row(children: [
                  Expanded(
                      flex: 5,
                      child: Text('Item',
                          style: TextStyle(
                              color: C.textMuted,
                              fontSize: 9,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.4))),
                  SizedBox(
                      width: 56,
                      child: Text('Qty',
                          textAlign: TextAlign.right,
                          style: TextStyle(
                              color: C.textMuted,
                              fontSize: 9,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.4))),
                  SizedBox(
                      width: 66,
                      child: Text('Rate',
                          textAlign: TextAlign.right,
                          style: TextStyle(
                              color: C.textMuted,
                              fontSize: 9,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.4))),
                  SizedBox(
                      width: 70,
                      child: Text('Amount',
                          textAlign: TextAlign.right,
                          style: TextStyle(
                              color: C.textMuted,
                              fontSize: 9,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.4))),
                ]),
                const SizedBox(height: 6),
                // Rows
                ..._items!.map((it) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(children: [
                        Expanded(
                            flex: 5,
                            child: Text(it.productName,
                                style: TextStyle(color: C.text, fontSize: 11.5),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis)),
                        SizedBox(
                            width: 56,
                            child: Text('×${fmtQty(it.quantity)}',
                                textAlign: TextAlign.right,
                                style: TextStyle(
                                    color: C.textSub, fontSize: 11.5))),
                        SizedBox(
                            width: 66,
                            child: Text('Rs ${it.unitPrice.toStringAsFixed(0)}',
                                textAlign: TextAlign.right,
                                style: TextStyle(
                                    color: C.textSub, fontSize: 11.5))),
                        SizedBox(
                            width: 70,
                            child: Text('Rs ${_fmtAmt(it.subtotal)}',
                                textAlign: TextAlign.right,
                                style: TextStyle(
                                    color: C.text,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600))),
                      ]),
                    )),
                const SizedBox(height: 8),
                Divider(color: C.cardBorder.withOpacity(0.6), height: 1),
                const SizedBox(height: 8),
                // Items total — may differ from txn.amount on a split sale
                Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                  Text('Items Total  ',
                      style: TextStyle(color: C.textSub, fontSize: 11)),
                  Text(
                      'Rs ${_fmtAmt(_items!.fold<double>(0, (s, i) => s + i.subtotal))}',
                      style: const TextStyle(
                          color: AppColors.green,
                          fontSize: 13,
                          fontWeight: FontWeight.w700)),
                ]),
              ]),
            ),
        ],

        // ── Note ─────────────────────────────────────────────────────────
        if (txn.note.isNotEmpty) ...[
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

  String _fmtAmt(double v) {
    if (v >= 1000)
      return '${v ~/ 1000},${(v % 1000).toStringAsFixed(0).padLeft(3, '0')}';
    return v.toStringAsFixed(0);
  }
}

// ─── Helpers ──────────────────────────────────────────────────────────────────

String _fmt(double v) {
  if (v >= 1000)
    return '${v ~/ 1000},${(v % 1000).toStringAsFixed(0).padLeft(3, '0')}';
  return v.toStringAsFixed(0);
}

// ─── Receipt options dialog (unchanged) ──────────────────────────────────────

void _showReceiptOptions(BuildContext context, Customer customer,
    KataPaymentModel payment, double remaining) {
  Get.dialog(Dialog(
    backgroundColor: Colors.transparent,
    child: Container(
      decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: C.cardBorder)),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 16, 14),
          child: Row(children: [
            Text('✅ Payment Recorded',
                style: TextStyle(
                    color: C.text, fontSize: 15, fontWeight: FontWeight.w700)),
            const Spacer(),
            GestureDetector(
                onTap: () => Get.back(),
                child: Icon(Icons.close_rounded, color: C.textSub, size: 18)),
          ]),
        ),
        Divider(color: C.cardBorder, height: 1),
        Padding(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              Text(
                  'Rs ${payment.amount.toStringAsFixed(0)} paid by ${customer.name}',
                  style: TextStyle(color: C.text, fontSize: 13),
                  textAlign: TextAlign.center),
              const SizedBox(height: 4),
              // Show remaining balance (negative = credit stored)
              Text(
                remaining < 0
                    ? 'Credit stored: Rs ${remaining.abs().toStringAsFixed(0)}'
                    : 'Remaining balance: Rs ${remaining.toStringAsFixed(0)}',
                style: TextStyle(
                    color: remaining < 0 ? AppColors.green : AppColors.orange,
                    fontSize: 12),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              Row(children: [
                Expanded(
                    child: GestureDetector(
                  onTap: () {
                    Get.back();
                    ReceiptService.instance.printKataReceipt(
                        customer: customer,
                        payment: payment,
                        remainingBalance: remaining);
                  },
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
                  onTap: () {
                    Get.back();
                    ReceiptService.instance.saveKataReceiptPdf(
                        customer: customer,
                        payment: payment,
                        remainingBalance: remaining);
                  },
                  child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                          color: AppColors.primary.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                              color: AppColors.primary.withOpacity(0.4))),
                      child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.picture_as_pdf_rounded,
                                color: AppColors.primary, size: 16),
                            SizedBox(width: 6),
                            Text('Save PDF',
                                style: TextStyle(
                                    color: AppColors.primary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600)),
                          ])),
                )),
              ]),
              const SizedBox(height: 8),
              GestureDetector(
                  onTap: () => Get.back(),
                  child: Text('Skip',
                      style: TextStyle(color: C.textSub, fontSize: 12))),
            ])),
      ]),
    ),
  ));
}

// ─── Statement print dialog (unchanged) ──────────────────────────────────────

void _showStatementPrint(BuildContext context, Customer customer) async {
  final ctrl = Get.find<CustomerController>();
  final allTxns = await ctrl.loadTransactions(customer.id);
  String filterLabel = 'All Time';
  List<KataPaymentModel> filtered = allTxns;

  showDialog(
      context: context,
      builder: (_) {
        final selectedFilter = 'All'.obs;
        return Obx(() {
          switch (selectedFilter.value) {
            case 'This Month':
              final now = DateTime.now();
              filtered = allTxns
                  .where((t) =>
                      t.createdAt.year == now.year &&
                      t.createdAt.month == now.month)
                  .toList();
              filterLabel = '${[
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
              ][now.month - 1]} ${now.year}';
              break;
            case 'Last Month':
              final now = DateTime.now();
              final last = DateTime(now.month == 1 ? now.year - 1 : now.year,
                  now.month == 1 ? 12 : now.month - 1);
              filtered = allTxns
                  .where((t) =>
                      t.createdAt.year == last.year &&
                      t.createdAt.month == last.month)
                  .toList();
              filterLabel = '${[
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
              ][last.month - 1]} ${last.year}';
              break;
            default:
              filtered = allTxns;
              filterLabel = 'All Time';
          }
          return Dialog(
            backgroundColor: Colors.transparent,
            child: Container(
              decoration: BoxDecoration(
                  color: C.card,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: C.cardBorder)),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 16, 14),
                  child: Row(children: [
                    const Icon(Icons.summarize_rounded,
                        color: AppColors.primary, size: 18),
                    const SizedBox(width: 8),
                    Text('Kata Statement — ${customer.name}',
                        style: TextStyle(
                            color: C.text,
                            fontSize: 14,
                            fontWeight: FontWeight.w700)),
                    const Spacer(),
                    GestureDetector(
                        onTap: () => Get.back(),
                        child: Icon(Icons.close_rounded,
                            color: C.textSub, size: 18)),
                  ]),
                ),
                Divider(color: C.cardBorder, height: 1),
                Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(children: [
                      Align(
                          alignment: Alignment.centerLeft,
                          child: Text('Select Period',
                              style: TextStyle(
                                  color: C.textSub,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600))),
                      const SizedBox(height: 8),
                      Row(children: [
                        for (final f in ['All', 'This Month', 'Last Month'])
                          Expanded(
                              child: GestureDetector(
                            onTap: () => selectedFilter.value = f,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 130),
                              margin: const EdgeInsets.only(right: 6),
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              decoration: BoxDecoration(
                                color: selectedFilter.value == f
                                    ? AppColors.primary.withOpacity(0.12)
                                    : C.bg,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                    color: selectedFilter.value == f
                                        ? AppColors.primary
                                        : C.cardBorder,
                                    width: selectedFilter.value == f ? 1.5 : 1),
                              ),
                              child: Text(f,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                      color: selectedFilter.value == f
                                          ? AppColors.primary
                                          : C.textSub,
                                      fontSize: 11,
                                      fontWeight: selectedFilter.value == f
                                          ? FontWeight.w600
                                          : FontWeight.w400)),
                            ),
                          )),
                      ]),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                            color: C.bg,
                            borderRadius: BorderRadius.circular(8)),
                        child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('${filtered.length} transactions',
                                  style: TextStyle(
                                      color: C.textSub, fontSize: 12)),
                              Text('Filter: $filterLabel',
                                  style: const TextStyle(
                                      color: AppColors.primary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600)),
                            ]),
                      ),
                      const SizedBox(height: 14),
                      Row(children: [
                        Expanded(
                            child: GestureDetector(
                          onTap: filtered.isEmpty
                              ? null
                              : () {
                                  Get.back();
                                  ReceiptService.instance.printKataStatement(
                                      customer: customer,
                                      transactions: filtered,
                                      filterLabel: filterLabel);
                                },
                          child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              margin: const EdgeInsets.only(right: 8),
                              decoration: BoxDecoration(
                                  color: filtered.isEmpty ? C.card : C.bg,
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
                          onTap: filtered.isEmpty
                              ? null
                              : () {
                                  Get.back();
                                  ReceiptService.instance.saveKataStatementPdf(
                                      customer: customer,
                                      transactions: filtered,
                                      filterLabel: filterLabel);
                                },
                          child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                  color: filtered.isEmpty
                                      ? C.card
                                      : AppColors.primary.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                      color: filtered.isEmpty
                                          ? C.cardBorder
                                          : AppColors.primary
                                              .withOpacity(0.4))),
                              child: const Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.picture_as_pdf_rounded,
                                        color: AppColors.primary, size: 16),
                                    SizedBox(width: 6),
                                    Text('Save PDF',
                                        style: TextStyle(
                                            color: AppColors.primary,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600)),
                                  ])),
                        )),
                      ]),
                    ])),
              ]),
            ),
          );
        });
      });
}

// ─── Payment Modal ────────────────────────────────────────────────────────────

void _showPaymentModal(BuildContext context, CustomerModel customer,
    {double? prefillAmount}) {
  final ctrl = Get.find<CustomerController>();
  final amountCtrl = TextEditingController(
      text: prefillAmount != null && prefillAmount > 0
          ? prefillAmount.toStringAsFixed(0)
          : '');
  final noteCtrl = TextEditingController();
  final method = 'Cash'.obs;

  showDialog(
      context: context,
      builder: (_) => Dialog(
            backgroundColor: Colors.transparent,
            child: Container(
              width: 400,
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
                          Text('Record Payment',
                              style: TextStyle(
                                  color: C.text,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700)),
                          Text(customer.name,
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
                          // Outstanding
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 11),
                            decoration: BoxDecoration(
                                color: AppColors.red.withOpacity(0.06),
                                borderRadius: BorderRadius.circular(9),
                                border: Border.all(
                                    color: AppColors.red.withOpacity(0.2))),
                            child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text('Outstanding Kata',
                                      style: TextStyle(
                                          color: C.textSub, fontSize: 12)),
                                  Text('Rs ${_fmt(customer.kataBalance)}',
                                      style: const TextStyle(
                                          color: AppColors.red,
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800)),
                                ]),
                          ),
                          const SizedBox(height: 10),
                          // Info about overpayment
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                                color: AppColors.green.withOpacity(0.06),
                                borderRadius: BorderRadius.circular(8)),
                            child: Row(children: [
                              const Icon(Icons.info_outline_rounded,
                                  color: AppColors.green, size: 14),
                              const SizedBox(width: 8),
                              Expanded(
                                  child: Text(
                                'If you pay more than outstanding, the extra becomes store credit for the customer.',
                                style:
                                    TextStyle(color: C.textSub, fontSize: 11),
                              )),
                            ]),
                          ),
                          const SizedBox(height: 14),
                          Text('Amount (Rs)',
                              style: TextStyle(
                                  color: C.textSub,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600)),
                          const SizedBox(height: 6),
                          TextField(
                            controller: amountCtrl,
                            autofocus: prefillAmount == null,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                  RegExp(r'[\d.]'))
                            ],
                            style: TextStyle(
                                color: C.text,
                                fontSize: 18,
                                fontWeight: FontWeight.w700),
                            decoration: InputDecoration(
                              hintText: '0',
                              hintStyle: TextStyle(
                                  color: C.textMuted,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700),
                              prefixText: 'Rs  ',
                              prefixStyle: TextStyle(
                                  color: C.textSub,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600),
                              filled: true,
                              fillColor: C.bg,
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 14),
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: BorderSide(color: C.cardBorder)),
                              enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: BorderSide(color: C.cardBorder)),
                              focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: const BorderSide(
                                      color: AppColors.green, width: 2)),
                            ),
                          ),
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
                                  ('EasyPaisa', '📱'),
                                  ('JazzCash', '🟠'),
                                  ('Card', '💳')
                                ])
                                  Expanded(
                                      child: GestureDetector(
                                    onTap: () => method.value = m.$1,
                                    child: AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 130),
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 10),
                                      margin: const EdgeInsets.only(right: 6),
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
                                            style:
                                                const TextStyle(fontSize: 18)),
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
                          Text('Note (optional)',
                              style: TextStyle(
                                  color: C.textSub,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600)),
                          const SizedBox(height: 6),
                          TextField(
                            controller: noteCtrl,
                            style: TextStyle(color: C.text, fontSize: 13),
                            decoration: InputDecoration(
                              hintText: 'e.g. Monthly payment',
                              hintStyle:
                                  TextStyle(color: C.textMuted, fontSize: 13),
                              filled: true,
                              fillColor: C.bg,
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 10),
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  borderSide: BorderSide(color: C.cardBorder)),
                              enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  borderSide: BorderSide(color: C.cardBorder)),
                              focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  borderSide: const BorderSide(
                                      color: AppColors.primary, width: 1.5)),
                            ),
                          ),
                          const SizedBox(height: 18),
                          GestureDetector(
                            onTap: () {
                              final amount =
                                  double.tryParse(amountCtrl.text) ?? 0;
                              if (amount <= 0) {
                                Get.snackbar('Required', 'Enter a valid amount',
                                    backgroundColor: C.card,
                                    colorText: AppColors.red);
                                return;
                              }
                              final note = noteCtrl.text.trim();
                              final payMethod = method.value;
                              ctrl.recordPayment(
                                  customer.id, amount, payMethod, note);
                              Get.back();
                              final remaining = customer.kataBalance -
                                  amount; // can be negative = credit
                              final fakePayment = KataPaymentModel(
                                id: 'temp',
                                customerId: customer.id,
                                amount: amount,
                                paymentMethod: payMethod,
                                note: note,
                                type: TransactionType.payment,
                                createdAt: DateTime.now(),
                              );
                              _showReceiptOptions(
                                  context, customer, fakePayment, remaining);
                            },
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(vertical: 14),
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
                        ])),
              ]),
            ),
          ));
}
