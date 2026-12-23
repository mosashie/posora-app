import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:posora/src/controllers/sales_controller.dart';
import 'package:posora/src/models/app_models.dart';
import 'package:posora/src/theme/ai_app_theme.dart';
import 'package:posora/src/utils/recipe_services.dart';

class MobileSales extends StatelessWidget {
  MobileSales({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<SalesController>();

    return Column(children: [
      // Search bar
      Container(
        color: C.card,
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: TextField(
          controller: ctrl.searchController,
          onChanged: (v) => ctrl.searchQuery.value = v,
          style: TextStyle(color: C.text, fontSize: 13),
          decoration: InputDecoration(
            hintText: 'Search invoice, customer, product...',
            hintStyle: TextStyle(color: C.textMuted, fontSize: 13),
            prefixIcon: Icon(Icons.search_rounded, color: C.textSub, size: 18),
            suffixIcon: Obx(() => ctrl.searchQuery.value.isNotEmpty
                ? GestureDetector(
                    onTap: () {
                      ctrl.searchController.clear();
                      ctrl.searchQuery.value = '';
                    },
                    child:
                        Icon(Icons.close_rounded, color: C.textSub, size: 14))
                : const SizedBox.shrink()),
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
      ),

      // KPI strip
      Obx(() => Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
                color: C.bg,
                border: Border(bottom: BorderSide(color: C.cardBorder))),
            child: Row(children: [
              _kpiChip(
                  'Total', 'Rs ${_fmt(ctrl.totalRevenue)}', AppColors.green),
              const SizedBox(width: 8),
              _kpiChip('Cash', 'Rs ${_fmt(ctrl.totalCash)}', AppColors.primary),
              const SizedBox(width: 8),
              _kpiChip('Kata', 'Rs ${_fmt(ctrl.totalKata)}', AppColors.orange),
              const SizedBox(width: 8),
              _kpiChip('Count', '${ctrl.totalSalesCount}', C.textSub),
            ]),
          )),

      // Revenue chart
      Obx(() {
        final list = ctrl.filtered;
        if (list.isEmpty) return const SizedBox.shrink();
        return Container(
          height: 120,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: _SalesSparkline(sales: list),
        );
      }),

      // Filter tabs
      Obx(() => Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (final m in ctrl.paymentMethods)
                  GestureDetector(
                    onTap: () => ctrl.filterMethod.value = m,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 130),
                      margin: const EdgeInsets.only(right: 8),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: ctrl.filterMethod.value == m
                            ? AppColors.primary.withOpacity(0.12)
                            : C.card,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                            color: ctrl.filterMethod.value == m
                                ? AppColors.primary
                                : C.cardBorder,
                            width: ctrl.filterMethod.value == m ? 1.5 : 1),
                      ),
                      child: Text(m,
                          style: TextStyle(
                              color: ctrl.filterMethod.value == m
                                  ? AppColors.primary
                                  : C.textSub,
                              fontSize: 12,
                              fontWeight: ctrl.filterMethod.value == m
                                  ? FontWeight.w600
                                  : FontWeight.w400)),
                    ),
                  ),
              ]),
            ),
          )),

      // Sales list
      Expanded(
        child: Obx(() {
          if (ctrl.isLoading.value) {
            return const Center(
                child: CircularProgressIndicator(color: AppColors.primary));
          }
          final list = ctrl.filtered;
          if (list.isEmpty) {
            return Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('🧾', style: TextStyle(fontSize: 36)),
              const SizedBox(height: 10),
              Text('No sales found',
                  style: TextStyle(color: C.textSub, fontSize: 13)),
            ]));
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            itemCount: list.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (_, i) => _SaleTile(sw: list[i]),
          );
        }),
      ),
    ]);
  }

  Widget _kpiChip(String label, String value, Color color) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 7),
          decoration: BoxDecoration(
            color: color.withOpacity(0.08),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(children: [
            Text(value,
                style: TextStyle(
                    color: color, fontSize: 12, fontWeight: FontWeight.w700),
                maxLines: 1,
                overflow: TextOverflow.ellipsis),
            Text(label, style: TextStyle(color: C.textSub, fontSize: 9)),
          ]),
        ),
      );
}

// ─── Sales sparkline chart ────────────────────────────────────────────────────

class _SalesSparkline extends StatelessWidget {
  final List<SaleWithItems> sales;
  const _SalesSparkline({required this.sales});

  @override
  Widget build(BuildContext context) {
    // Group by day (last 14)
    final dayMap = <int, double>{};
    final now = DateTime.now();
    for (int i = 13; i >= 0; i--) {
      final d = now.subtract(Duration(days: i));
      final key = 13 - i;
      final rev = sales
          .where((s) =>
              s.sale.createdAt.year == d.year &&
              s.sale.createdAt.month == d.month &&
              s.sale.createdAt.day == d.day &&
              s.sale.total > 0)
          .fold(0.0, (sum, s) => sum + s.sale.total);
      dayMap[key] = rev;
    }
    final spots =
        dayMap.entries.map((e) => FlSpot(e.key.toDouble(), e.value)).toList();
    final maxY = spots.map((s) => s.y).fold(0.0, (a, b) => a > b ? a : b);
    if (maxY == 0) return const SizedBox.shrink();

    return LineChart(
      LineChartData(
        minY: 0,
        maxY: maxY * 1.2,
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        titlesData: const FlTitlesData(
          leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            color: AppColors.primary,
            barWidth: 2.5,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  AppColors.primary.withOpacity(0.25),
                  AppColors.primary.withOpacity(0.02),
                ],
              ),
            ),
          ),
        ],
      ),
      duration: const Duration(milliseconds: 400),
    );
  }
}

// ─── Sale tile ────────────────────────────────────────────────────────────────

class _SaleTile extends StatelessWidget {
  final SaleWithItems sw;
  _SaleTile({required this.sw});

  static const _colors = {
    'Cash': Color(0xFF00C896),
    'Online': Color(0xFF4F6EF7),
    'Kata': Color(0xFFFF8C42),
    'Split': Color(0xFF9B59B6),
  };

  @override
  Widget build(BuildContext context) {
    final sale = sw.sale;
    final isReturn = sale.total < 0;
    final color = isReturn
        ? AppColors.red
        : (_colors[sale.paymentMethod] ?? AppColors.primary);

    return GestureDetector(
      onTap: () => _showDetail(context),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
              color: isReturn ? AppColors.red.withOpacity(0.3) : C.cardBorder),
        ),
        child: Row(children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Center(
                child: Text(isReturn ? '↩️' : _icon(sale.paymentMethod),
                    style: const TextStyle(fontSize: 18))),
          ),
          const SizedBox(width: 12),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Row(children: [
                  Text(sale.invoiceNo,
                      style: TextStyle(
                          color: C.text,
                          fontSize: 13,
                          fontWeight: FontWeight.w600)),
                  const SizedBox(width: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                        color: color.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(4)),
                    child: Text(isReturn ? 'RETURN' : sale.paymentMethod,
                        style: TextStyle(
                            color: color,
                            fontSize: 9,
                            fontWeight: FontWeight.w700)),
                  ),
                ]),
                const SizedBox(height: 2),
                Text(
                  '${sw.customer?.name ?? 'Walk-in'}  ·  '
                  '${sale.createdAt.day}/${sale.createdAt.month}/${sale.createdAt.year}',
                  style: TextStyle(color: C.textSub, fontSize: 11),
                ),
              ])),
          Text('${isReturn ? '-' : ''}Rs ${_fmt(sale.total.abs())}',
              style: TextStyle(
                  color: isReturn ? AppColors.red : C.text,
                  fontSize: 14,
                  fontWeight: FontWeight.w800)),
        ]),
      ),
    );
  }

  String _icon(String m) {
    switch (m) {
      case 'Cash':
        return '💵';
      case 'Online':
        return '📱';
      case 'Kata':
        return '📒';
      default:
        return '🧾';
    }
  }

  void _showDetail(BuildContext context) {
    final sale = sw.sale;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        maxChildSize: 0.92,
        builder: (_, sc) => Container(
          decoration: BoxDecoration(
            color: C.card,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(children: [
            Container(
              margin: const EdgeInsets.only(top: 10),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                  color: C.cardBorder, borderRadius: BorderRadius.circular(2)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Row(children: [
                Text('${sale.invoiceNo}',
                    style: TextStyle(
                        color: C.text,
                        fontSize: 16,
                        fontWeight: FontWeight.w700)),
                const Spacer(),
                GestureDetector(
                  onTap: () => ReceiptService.instance.printReceipt(
                      sale: sale, items: sw.items, customer: sw.customer),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                        color: C.bg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: C.cardBorder)),
                    child:
                        Icon(Icons.print_rounded, color: C.textSub, size: 18),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => ReceiptService.instance.savePdf(
                      sale: sale, items: sw.items, customer: sw.customer),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                        color: AppColors.primary.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                            color: AppColors.primary.withOpacity(0.3))),
                    child: const Icon(Icons.picture_as_pdf_rounded,
                        color: AppColors.primary, size: 18),
                  ),
                ),
              ]),
            ),
            Expanded(
              child: ListView(
                controller: sc,
                padding: const EdgeInsets.all(16),
                children: [
                  // Items
                  ...sw.items.map((item) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(children: [
                          Expanded(
                              child: Text(item.productName,
                                  style:
                                      TextStyle(color: C.text, fontSize: 13))),
                          Text('×${item.quantity}',
                              style: TextStyle(color: C.textSub, fontSize: 13)),
                          const SizedBox(width: 12),
                          Text('Rs ${_fmt(item.subtotal.abs())}',
                              style: TextStyle(
                                  color: C.text,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600)),
                        ]),
                      )),
                  const Divider(height: 16),
                  // Totals
                  _tRow('Subtotal', 'Rs ${_fmt(sale.subtotal.abs())}'),
                  if (sale.discountAmount > 0)
                    _tRow('Discount', '- Rs ${_fmt(sale.discountAmount)}',
                        vc: AppColors.green),
                  if (sale.taxAmount > 0)
                    _tRow('GST', '+ Rs ${_fmt(sale.taxAmount)}',
                        vc: AppColors.orange),
                  const Divider(height: 16),
                  Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('TOTAL',
                            style: TextStyle(
                                color: C.text,
                                fontSize: 15,
                                fontWeight: FontWeight.w800)),
                        Text('Rs ${_fmt(sale.total.abs())}',
                            style: const TextStyle(
                                color: AppColors.green,
                                fontSize: 18,
                                fontWeight: FontWeight.w800)),
                      ]),
                  if (sale.cashReceived > 0) ...[
                    const SizedBox(height: 8),
                    _tRow('Paid (${sale.paymentMethod})',
                        'Rs ${_fmt(sale.cashReceived)}'),
                    if (sale.change > 0)
                      _tRow('Change', 'Rs ${_fmt(sale.change)}',
                          vc: AppColors.green),
                  ],
                ],
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _tRow(String l, String v, {Color? vc}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child:
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(l, style: TextStyle(color: C.textSub, fontSize: 12)),
          Text(v,
              style: TextStyle(
                  color: vc ?? C.text,
                  fontSize: 12,
                  fontWeight: FontWeight.w600)),
        ]),
      );
}

String _fmt(double v) {
  if (v >= 1000)
    return '${v ~/ 1000},${(v % 1000).toStringAsFixed(0).padLeft(3, '0')}';
  return v.toStringAsFixed(0);
}
