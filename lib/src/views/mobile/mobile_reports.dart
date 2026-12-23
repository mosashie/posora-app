import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:posora/src/controllers/reports_controller.dart';
import 'package:posora/src/theme/ai_app_theme.dart';

class MobileReports extends StatelessWidget {
  MobileReports({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<ReportController>();

    return Column(children: [
      // Period tabs
      Obx(() => Container(
            color: C.card,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: Row(children: [
              ...ReportPeriod.values.map((p) {
                final sel = ctrl.selectedPeriod.value == p;
                return Expanded(
                  child: GestureDetector(
                    onTap: () => ctrl.selectedPeriod.value = p,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: sel ? AppColors.primary : C.bg,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(p.label,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              color: sel ? Colors.white : C.textSub,
                              fontSize: 12,
                              fontWeight:
                                  sel ? FontWeight.w700 : FontWeight.w400)),
                    ),
                  ),
                );
              }),
            ]),
          )),

      Expanded(
        child: Obx(() {
          if (ctrl.isLoading.value) {
            return const Center(
                child: CircularProgressIndicator(color: AppColors.primary));
          }
          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              // KPI cards 2x3
              Row(children: [
                _kpi('Revenue', 'Rs ${_fmt(ctrl.obxTotalRevenue)}',
                    AppColors.green, Icons.trending_up_rounded),
                const SizedBox(width: 10),
                _kpi('Net Profit', 'Rs ${_fmt(ctrl.obxNetProfit)}',
                    AppColors.primary, Icons.account_balance_rounded),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                _kpi('Cash', 'Rs ${_fmt(ctrl.obxCashRevenue)}',
                    const Color(0xFF00C896), Icons.payments_rounded),
                const SizedBox(width: 10),
                _kpi('Kata', 'Rs ${_fmt(ctrl.obxKataRevenue)}',
                    AppColors.orange, Icons.book_rounded),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                _kpi('Expenses', 'Rs ${_fmt(ctrl.obxTotalExpenses)}',
                    AppColors.red, Icons.arrow_downward_rounded),
                const SizedBox(width: 10),
                _kpi('Kata Due', 'Rs ${_fmt(ctrl.obxOutstanding)}',
                    const Color(0xFFFF4D6A), Icons.warning_amber_rounded),
              ]),
              const SizedBox(height: 20),

              // Revenue vs Expenses Bar Chart
              _chartCard(
                title: 'Revenue vs Expenses',
                subtitle: ctrl.obxPeriodLabel,
                child: SizedBox(
                  height: 200,
                  child: _RevenueBarChart(ctrl: ctrl),
                ),
              ),
              const SizedBox(height: 16),

              // Expense breakdown Pie chart
              _chartCard(
                title: 'Expense Breakdown',
                subtitle: 'By category',
                child: SizedBox(
                  height: 200,
                  child: _ExpensePieChart(ctrl: ctrl),
                ),
              ),
              const SizedBox(height: 16),

              // Top products
              _chartCard(
                title: 'Top Products',
                subtitle: 'By revenue',
                child: _TopProductsList(ctrl: ctrl),
              ),
              const SizedBox(height: 16),

              // Customer stats
              _chartCard(
                title: 'Customer Stats',
                subtitle: 'Activity overview',
                child: _CustomerStats(ctrl: ctrl),
              ),
            ]),
          );
        }),
      ),
    ]);
  }

  Widget _kpi(String label, String value, Color color, IconData icon) =>
      Expanded(
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: color.withOpacity(0.08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: color.withOpacity(0.2)),
          ),
          child: Row(children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: color.withOpacity(0.15),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(icon, color: color, size: 17),
            ),
            const SizedBox(width: 8),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(value,
                      style: TextStyle(
                          color: color,
                          fontSize: 13,
                          fontWeight: FontWeight.w800),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  Text(label, style: TextStyle(color: C.textSub, fontSize: 10)),
                ])),
          ]),
        ),
      );

  Widget _chartCard(
          {required String title,
          required String subtitle,
          required Widget child}) =>
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: C.cardBorder),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title,
              style: TextStyle(
                  color: C.text, fontSize: 14, fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text(subtitle, style: TextStyle(color: C.textSub, fontSize: 11)),
          const SizedBox(height: 14),
          child,
        ]),
      );
}

// ─── Revenue bar chart ────────────────────────────────────────────────────────

class _RevenueBarChart extends StatelessWidget {
  final ReportController ctrl;
  _RevenueBarChart({required this.ctrl});

  @override
  Widget build(BuildContext context) {
    final data = ctrl.obxChartData;
    if (data.isEmpty) return const Center(child: Text('No data'));

    final maxY =
        data.fold<double>(0, (m, p) => m > p.revenue ? m : p.revenue) * 1.2;

    return BarChart(
      BarChartData(
        maxY: maxY > 0 ? maxY : 1000,
        barTouchData: BarTouchData(enabled: true),
        titlesData: FlTitlesData(
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 44,
              getTitlesWidget: (v, _) => Text(
                'Rs ${_k(v)}',
                style: TextStyle(color: C.textSub, fontSize: 8),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (v, _) {
                final i = v.toInt();
                if (i < 0 || i >= data.length) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(data[i].label,
                      style: TextStyle(color: C.textSub, fontSize: 8)),
                );
              },
            ),
          ),
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        gridData: FlGridData(
          drawVerticalLine: false,
          getDrawingHorizontalLine: (_) =>
              FlLine(color: C.cardBorder.withOpacity(0.5), strokeWidth: 0.5),
        ),
        borderData: FlBorderData(show: false),
        barGroups: data.asMap().entries.map((e) {
          final i = e.key;
          final pt = e.value;
          return BarChartGroupData(
            x: i,
            barRods: [
              BarChartRodData(
                toY: pt.revenue,
                color: const Color(0xFF4F6EF7),
                width: 8,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(4)),
              ),
              BarChartRodData(
                toY: pt.expenses,
                color: const Color(0xFFFF4D6A),
                width: 8,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(4)),
              ),
            ],
          );
        }).toList(),
      ),
      //  duration: const Duration(milliseconds: 400),
    );
  }
}

// ─── Expense pie chart ────────────────────────────────────────────────────────

class _ExpensePieChart extends StatefulWidget {
  final ReportController ctrl;
  const _ExpensePieChart({required this.ctrl});
  @override
  State<_ExpensePieChart> createState() => _ExpensePieChartState();
}

class _ExpensePieChartState extends State<_ExpensePieChart> {
  int _touched = -1;

  @override
  Widget build(BuildContext context) {
    final salary = widget.ctrl.obxSalaryExp;
    final bills = widget.ctrl.obxBillExp;
    final other = widget.ctrl.obxOtherExp;
    final total = salary + bills + other;
    if (total == 0)
      return Center(
          child: Text('No expenses', style: TextStyle(color: C.textSub)));

    return Row(children: [
      Expanded(
        child: PieChart(
          PieChartData(
            pieTouchData: PieTouchData(
              touchCallback: (e, r) {
                setState(() {
                  if (!e.isInterestedForInteractions ||
                      r == null ||
                      r.touchedSection == null) {
                    _touched = -1;
                    return;
                  }
                  _touched = r.touchedSection!.touchedSectionIndex;
                });
              },
            ),
            sections: [
              _section('Salary', salary, total, const Color(0xFF4F6EF7), 0),
              _section('Bills', bills, total, const Color(0xFFFF8C42), 1),
              _section('Other', other, total, const Color(0xFF9B59B6), 2),
            ],
            centerSpaceRadius: 40,
            sectionsSpace: 2,
          ),
          // duration: const Duration(milliseconds: 400),
        ),
      ),
      const SizedBox(width: 12),
      Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        _legend('Salary', const Color(0xFF4F6EF7), salary),
        const SizedBox(height: 8),
        _legend('Bills', const Color(0xFFFF8C42), bills),
        const SizedBox(height: 8),
        _legend('Other', const Color(0xFF9B59B6), other),
      ]),
    ]);
  }

  PieChartSectionData _section(
      String title, double v, double total, Color color, int i) {
    final isTouched = i == _touched;
    final pct = total > 0 ? (v / total * 100).toStringAsFixed(0) : '0';
    return PieChartSectionData(
      value: v,
      color: color,
      radius: isTouched ? 55 : 46,
      title: '$pct%',
      titleStyle: TextStyle(
          color: Colors.white,
          fontSize: isTouched ? 13 : 11,
          fontWeight: FontWeight.w700),
    );
  }

  Widget _legend(String label, Color color, double value) => Row(children: [
        Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: TextStyle(color: C.textSub, fontSize: 11)),
          Text('Rs ${_fmt(value)}',
              style: TextStyle(
                  color: C.text, fontSize: 11, fontWeight: FontWeight.w700)),
        ]),
      ]);
}

// ─── Top products list ────────────────────────────────────────────────────────

class _TopProductsList extends StatelessWidget {
  final ReportController ctrl;
  _TopProductsList({required this.ctrl});

  @override
  Widget build(BuildContext context) {
    final products = ctrl.obxTopProducts;
    if (products.isEmpty)
      return Center(
          child: Text('No sales data', style: TextStyle(color: C.textSub)));
    final maxRev = products.first.revenue;
    return Column(
      children: products.take(6).toList().asMap().entries.map((e) {
        final idx = e.key;
        final prod = e.value;
        final frac = maxRev > 0 ? prod.revenue / maxRev : 0.0;
        final rankColors = [
          AppColors.orange,
          C.textSub,
          const Color(0xFF8B6914)
        ];
        final rc = idx < 3 ? rankColors[idx] : C.textMuted;
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(children: [
            Row(children: [
              SizedBox(
                  width: 22,
                  child: Text('#${idx + 1}',
                      style: TextStyle(
                          color: rc,
                          fontSize: 11,
                          fontWeight: FontWeight.w700))),
              Expanded(
                  child: Text(prod.name,
                      style: TextStyle(color: C.text, fontSize: 12),
                      overflow: TextOverflow.ellipsis)),
              Text('Rs ${_fmt(prod.revenue)}',
                  style: TextStyle(
                      color: C.text,
                      fontSize: 12,
                      fontWeight: FontWeight.w600)),
            ]),
            const SizedBox(height: 4),
            Row(children: [
              const SizedBox(width: 22),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: frac,
                    minHeight: 4,
                    backgroundColor: C.cardBorder,
                    valueColor: const AlwaysStoppedAnimation(AppColors.primary),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text('${prod.qty} sold',
                  style: TextStyle(color: C.textSub, fontSize: 10)),
            ]),
          ]),
        );
      }).toList(),
    );
  }
}

// ─── Customer stats ───────────────────────────────────────────────────────────

class _CustomerStats extends StatelessWidget {
  final ReportController ctrl;
  _CustomerStats({required this.ctrl});

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Row(children: [
        _stat('Active', '${ctrl.obxActiveCustomers}', AppColors.green),
        const SizedBox(width: 10),
        _stat('New', '${ctrl.obxNewCustomers}', AppColors.primary),
        const SizedBox(width: 10),
        _stat('With Kata', '${ctrl.obxKataCount}', AppColors.orange),
      ]),
      const SizedBox(height: 14),
      if (ctrl.obxTopCustomer != null) ...[
        Divider(color: C.cardBorder, height: 1),
        const SizedBox(height: 12),
        Row(children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.12),
                shape: BoxShape.circle),
            child: Center(
                child: Text(ctrl.obxTopCustomer!.initials,
                    style: const TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w700))),
          ),
          const SizedBox(width: 10),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text('Top Customer',
                    style: TextStyle(color: C.textSub, fontSize: 10)),
                Text(ctrl.obxTopCustomer!.name,
                    style: TextStyle(
                        color: C.text,
                        fontSize: 13,
                        fontWeight: FontWeight.w600)),
              ])),
          Text('Rs ${_fmt(ctrl.obxTopCustomer!.totalSpent)}',
              style: const TextStyle(
                  color: AppColors.green,
                  fontSize: 13,
                  fontWeight: FontWeight.w700)),
        ]),
      ],
    ]);
  }

  Widget _stat(String label, String value, Color color) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: color.withOpacity(0.08),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(children: [
            Text(value,
                style: TextStyle(
                    color: color, fontSize: 18, fontWeight: FontWeight.w800)),
            Text(label, style: TextStyle(color: C.textSub, fontSize: 10)),
          ]),
        ),
      );
}

// ─── Helpers ──────────────────────────────────────────────────────────────────

String _fmt(double v) {
  if (v >= 1000)
    return '${v ~/ 1000},${(v % 1000).toStringAsFixed(0).padLeft(3, '0')}';
  return v.toStringAsFixed(0);
}

String _k(double v) =>
    v >= 1000 ? '${(v / 1000).toStringAsFixed(0)}k' : v.toStringAsFixed(0);
