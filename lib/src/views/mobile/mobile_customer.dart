import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:posora/src/controllers/customer_controller.dart';
import 'package:posora/src/models/app_models.dart';
import 'package:posora/src/theme/ai_app_theme.dart';

class MobileCustomers extends StatelessWidget {
  MobileCustomers({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<CustomerController>();

    return Column(children: [
      // Search + filter bar
      Container(
        color: C.card,
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Column(children: [
          TextField(
            controller: ctrl.searchController,
            onChanged: (v) => ctrl.searchQuery.value = v,
            style: TextStyle(color: C.text, fontSize: 13),
            decoration: InputDecoration(
              hintText: 'Search customers...',
              hintStyle: TextStyle(color: C.textMuted, fontSize: 13),
              prefixIcon:
                  Icon(Icons.search_rounded, color: C.textSub, size: 18),
              filled: true,
              fillColor: C.bg,
              contentPadding: const EdgeInsets.symmetric(vertical: 10),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: C.cardBorder)),
              enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: C.cardBorder)),
              focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide:
                      const BorderSide(color: AppColors.primary, width: 1.5)),
            ),
          ),
          const SizedBox(height: 8),
          Obx(() => SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  for (final f in ['All', 'Kata Due', 'Clear'])
                    GestureDetector(
                      onTap: () => ctrl.filterStatus.value = f,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 130),
                        margin: const EdgeInsets.only(right: 8),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 6),
                        decoration: BoxDecoration(
                          color: ctrl.filterStatus.value == f
                              ? AppColors.primary.withOpacity(0.15)
                              : C.bg,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: ctrl.filterStatus.value == f
                                ? AppColors.primary
                                : C.cardBorder,
                            width: ctrl.filterStatus.value == f ? 1.5 : 1,
                          ),
                        ),
                        child: Text(f,
                            style: TextStyle(
                                color: ctrl.filterStatus.value == f
                                    ? AppColors.primary
                                    : C.textSub,
                                fontSize: 12,
                                fontWeight: ctrl.filterStatus.value == f
                                    ? FontWeight.w600
                                    : FontWeight.w400)),
                      ),
                    ),
                ]),
              )),
        ]),
      ),

      // Stats bar
      Obx(() => Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: C.bg,
              border: Border(bottom: BorderSide(color: C.cardBorder)),
            ),
            child: Row(children: [
              _stat('Total', '${ctrl.customers.length}', C.text),
              _divider(),
              _stat('Kata Due', '${ctrl.kataCount}', AppColors.orange),
              _divider(),
              _stat('Outstanding', 'Rs ${_fmt(ctrl.totalKata)}', AppColors.red),
            ]),
          )),

      // Customer list
      Expanded(
        child: Obx(() {
          if (ctrl.isLoading.value) {
            return const Center(
                child: CircularProgressIndicator(color: AppColors.primary));
          }
          final list = ctrl.filteredCustomers;
          if (list.isEmpty) {
            return Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('👥', style: TextStyle(fontSize: 36)),
              const SizedBox(height: 10),
              Text('No customers found',
                  style: TextStyle(color: C.textSub, fontSize: 13)),
            ]));
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: list.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (_, i) => _CustomerCard(customer: list[i]),
          );
        }),
      ),
    ]);
  }

  Widget _stat(String l, String v, Color vc) => Expanded(
        child: Column(children: [
          Text(v,
              style: TextStyle(
                  color: vc, fontSize: 14, fontWeight: FontWeight.w700)),
          Text(l, style: TextStyle(color: C.textSub, fontSize: 10)),
        ]),
      );

  Widget _divider() => Container(height: 28, width: 1, color: C.cardBorder);
}

// ─── Customer card ────────────────────────────────────────────────────────────

class _CustomerCard extends StatelessWidget {
  final CustomerModel customer;
  _CustomerCard({required this.customer});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => _showDetail(context),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: customer.kataBalance > 0
                ? AppColors.orange.withOpacity(0.3)
                : C.cardBorder,
          ),
        ),
        child: Row(children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.12),
              shape: BoxShape.circle,
            ),
            child: Center(
                child: Text(customer.initials,
                    style: const TextStyle(
                        color: AppColors.primary,
                        fontSize: 15,
                        fontWeight: FontWeight.w700))),
          ),
          const SizedBox(width: 12),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(customer.name,
                    style: TextStyle(
                        color: C.text,
                        fontSize: 14,
                        fontWeight: FontWeight.w600)),
                Text(customer.phone,
                    style: TextStyle(color: C.textSub, fontSize: 12)),
                Text(
                    '${customer.totalVisits} visits  ·  Rs ${_fmt(customer.totalSpent)} spent',
                    style: TextStyle(color: C.textMuted, fontSize: 11)),
              ])),
          if (customer.kataBalance > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.orange.withOpacity(0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(children: [
                Text('Kata',
                    style: TextStyle(
                        color: AppColors.orange,
                        fontSize: 9,
                        fontWeight: FontWeight.w600)),
                Text('Rs ${_fmt(customer.kataBalance)}',
                    style: const TextStyle(
                        color: AppColors.orange,
                        fontSize: 12,
                        fontWeight: FontWeight.w800)),
              ]),
            ),
        ]),
      ),
    );
  }

  void _showDetail(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _CustomerDetailSheet(customer: customer),
    );
  }
}

// ─── Customer detail sheet ────────────────────────────────────────────────────

class _CustomerDetailSheet extends StatefulWidget {
  final CustomerModel customer;
  const _CustomerDetailSheet({required this.customer});
  @override
  State<_CustomerDetailSheet> createState() => _CustomerDetailSheetState();
}

class _CustomerDetailSheetState extends State<_CustomerDetailSheet> {
  List<KataPaymentModel> _txns = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final ctrl = Get.find<CustomerController>();
    final txns = await ctrl.loadTransactions(widget.customer.id);
    if (mounted)
      setState(() {
        _txns = txns;
        _loading = false;
      });
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.customer;
    return DraggableScrollableSheet(
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      minChildSize: 0.4,
      builder: (_, scrollCtrl) => Container(
        decoration: BoxDecoration(
          color: C.card,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(children: [
          // Handle
          Container(
            margin: const EdgeInsets.only(top: 10),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
                color: C.cardBorder, borderRadius: BorderRadius.circular(2)),
          ),
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Row(children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.12),
                    shape: BoxShape.circle),
                child: Center(
                    child: Text(c.initials,
                        style: const TextStyle(
                            color: AppColors.primary,
                            fontSize: 17,
                            fontWeight: FontWeight.w700))),
              ),
              const SizedBox(width: 12),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(c.name,
                        style: TextStyle(
                            color: C.text,
                            fontSize: 16,
                            fontWeight: FontWeight.w700)),
                    Text(c.phone,
                        style: TextStyle(color: C.textSub, fontSize: 13)),
                  ])),
              if (c.kataBalance > 0)
                GestureDetector(
                  onTap: () => _showPayment(context),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppColors.green.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Row(children: [
                      Icon(Icons.payments_rounded,
                          color: AppColors.green, size: 14),
                      SizedBox(width: 5),
                      Text('Pay',
                          style: TextStyle(
                              color: AppColors.green,
                              fontSize: 13,
                              fontWeight: FontWeight.w600)),
                    ]),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 14),

          // Stats row
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: C.bg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(children: [
              _statCol(
                  'Total Spent', 'Rs ${_fmt(c.totalSpent)}', AppColors.green),
              _vDiv(),
              _statCol('Visits', '${c.totalVisits}', AppColors.primary),
              _vDiv(),
              _statCol('Kata Due', 'Rs ${_fmt(c.kataBalance)}',
                  c.kataBalance > 0 ? AppColors.red : AppColors.green),
            ]),
          ),
          const SizedBox(height: 14),

          // Spending line chart if we have txns
          if (!_loading && _txns.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _SpendingChart(txns: _txns),
            ),
            const SizedBox(height: 14),
          ],

          // Transaction list
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(children: [
              Text('Transactions',
                  style: TextStyle(
                      color: C.text,
                      fontSize: 14,
                      fontWeight: FontWeight.w700)),
              const Spacer(),
              Text('${_txns.length} total',
                  style: TextStyle(color: C.textSub, fontSize: 12)),
            ]),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(color: AppColors.primary))
                : _txns.isEmpty
                    ? Center(
                        child: Text('No transactions',
                            style: TextStyle(color: C.textSub)))
                    : ListView.separated(
                        controller: scrollCtrl,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: _txns.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (_, i) => _TxnTile(txn: _txns[i]),
                      ),
          ),
          const SizedBox(height: 16),
        ]),
      ),
    );
  }

  Widget _statCol(String l, String v, Color vc) => Expanded(
        child: Column(children: [
          Text(v,
              style: TextStyle(
                  color: vc, fontSize: 14, fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text(l, style: TextStyle(color: C.textSub, fontSize: 10)),
        ]),
      );

  Widget _vDiv() => Container(height: 30, width: 1, color: C.cardBorder);

  void _showPayment(BuildContext ctx) {
    final amtCtrl = TextEditingController();
    final method = 'Cash'.obs;
    final custCtrl = Get.find<CustomerController>();
    showModalBottomSheet(
      context: ctx,
      backgroundColor: C.card,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (_) => Padding(
        padding: EdgeInsets.fromLTRB(
            16, 16, 16, MediaQuery.of(ctx).viewInsets.bottom + 24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('Record Payment',
              style: TextStyle(
                  color: C.text, fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text('Outstanding: Rs ${_fmt(widget.customer.kataBalance)}',
              style: TextStyle(color: AppColors.orange, fontSize: 12)),
          const SizedBox(height: 14),
          TextField(
            controller: amtCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            autofocus: true,
            style: TextStyle(
                color: C.text, fontSize: 18, fontWeight: FontWeight.w700),
            decoration: InputDecoration(
              hintText: widget.customer.kataBalance.toStringAsFixed(0),
              prefixText: 'Rs  ',
              prefixStyle: TextStyle(color: C.textSub, fontSize: 16),
              filled: true,
              fillColor: C.bg,
              contentPadding: const EdgeInsets.all(14),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide:
                      const BorderSide(color: AppColors.green, width: 1.5)),
              enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: C.cardBorder)),
              focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide:
                      const BorderSide(color: AppColors.green, width: 1.5)),
            ),
          ),
          const SizedBox(height: 12),
          Obx(() => Row(children: [
                for (final m in ['Cash', 'EasyPaisa', 'JazzCash', 'Card'])
                  Expanded(
                    child: GestureDetector(
                      onTap: () => method.value = m,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 120),
                        margin: const EdgeInsets.only(right: 6),
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        decoration: BoxDecoration(
                          color: method.value == m
                              ? AppColors.green.withOpacity(0.12)
                              : C.bg,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                              color: method.value == m
                                  ? AppColors.green
                                  : C.cardBorder,
                              width: method.value == m ? 1.5 : 1),
                        ),
                        child: Text(m,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                color: method.value == m
                                    ? AppColors.green
                                    : C.textSub,
                                fontSize: 10,
                                fontWeight: method.value == m
                                    ? FontWeight.w700
                                    : FontWeight.w400)),
                      ),
                    ),
                  ),
              ])),
          const SizedBox(height: 14),
          GestureDetector(
            onTap: () {
              final amt = double.tryParse(amtCtrl.text) ?? 0;
              if (amt <= 0) return;
              custCtrl.recordPayment(widget.customer.id, amt, method.value, '');
              Navigator.pop(ctx);
              Navigator.pop(ctx); // close detail sheet too
            },
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                  color: AppColors.green,
                  borderRadius: BorderRadius.circular(12)),
              child: const Text('Confirm Payment',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w700)),
            ),
          ),
        ]),
      ),
    );
  }
}

// ─── Spending line chart ──────────────────────────────────────────────────────

class _SpendingChart extends StatelessWidget {
  final List<KataPaymentModel> txns;
  _SpendingChart({required this.txns});

  @override
  Widget build(BuildContext context) {
    // Group by month, sum amounts
    final monthMap = <int, double>{};
    for (final t in txns) {
      final key = t.createdAt.month;
      monthMap[key] = (monthMap[key] ?? 0) + t.amount;
    }
    if (monthMap.isEmpty) return const SizedBox.shrink();
    final keys = monthMap.keys.toList()..sort();
    final spots = keys
        .asMap()
        .entries
        .map((e) => FlSpot(e.key.toDouble(), monthMap[e.value]!))
        .toList();
    final maxY = spots.map((s) => s.y).reduce((a, b) => a > b ? a : b) * 1.2;
    const months = [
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

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: C.bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: C.cardBorder),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Transaction History',
            style: TextStyle(
                color: C.text, fontSize: 13, fontWeight: FontWeight.w600)),
        const SizedBox(height: 12),
        SizedBox(
          height: 100,
          child: LineChart(
            LineChartData(
              minY: 0,
              maxY: maxY,
              gridData: FlGridData(
                drawVerticalLine: false,
                getDrawingHorizontalLine: (_) => FlLine(
                    color: C.cardBorder.withOpacity(0.5), strokeWidth: 0.5),
              ),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                leftTitles:
                    const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles:
                    const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                topTitles:
                    const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 22,
                    getTitlesWidget: (v, _) {
                      final idx = v.toInt();
                      if (idx < 0 || idx >= keys.length)
                        return const SizedBox.shrink();
                      return Text(months[keys[idx] - 1],
                          style: TextStyle(color: C.textSub, fontSize: 9));
                    },
                  ),
                ),
              ),
              lineBarsData: [
                LineChartBarData(
                  spots: spots,
                  isCurved: true,
                  color: AppColors.primary,
                  barWidth: 2.5,
                  dotData: const FlDotData(show: true),
                  belowBarData: BarAreaData(
                    show: true,
                    color: AppColors.primary.withOpacity(0.08),
                  ),
                ),
              ],
            ),
            duration: const Duration(milliseconds: 400),
          ),
        ),
      ]),
    );
  }
}

// ─── Transaction tile ─────────────────────────────────────────────────────────

class _TxnTile extends StatelessWidget {
  final KataPaymentModel txn;
  _TxnTile({required this.txn});

  @override
  Widget build(BuildContext context) {
    final isPayment = txn.type == TransactionType.payment;
    final color = isPayment ? AppColors.green : AppColors.orange;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: C.bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: C.cardBorder),
      ),
      child: Row(children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8)),
          child: Icon(isPayment ? Icons.payments_rounded : Icons.book_rounded,
              color: color, size: 16),
        ),
        const SizedBox(width: 10),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(isPayment ? 'Payment' : 'Kata (Credit)',
              style: TextStyle(
                  color: C.text, fontSize: 12, fontWeight: FontWeight.w500)),
          Text(
              '${txn.createdAt.day}/${txn.createdAt.month}/${txn.createdAt.year}  ·  ${txn.paymentMethod}',
              style: TextStyle(color: C.textSub, fontSize: 11)),
        ])),
        Text('${isPayment ? '+' : '-'} Rs ${_fmt(txn.amount)}',
            style: TextStyle(
                color: color, fontSize: 13, fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

String _fmt(double v) {
  if (v >= 1000)
    return '${v ~/ 1000},${(v % 1000).toStringAsFixed(0).padLeft(3, '0')}';
  return v.toStringAsFixed(0);
}
