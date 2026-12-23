import 'dart:math';
import 'package:flutter/material.dart';

import 'package:get/get.dart';
import 'package:posora/src/controllers/reports_controller.dart';
import 'package:posora/src/theme/ai_app_theme.dart';
import 'package:posora/utils/chart_utils.dart';

class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    Get.find<ReportController>();
    return Container(
      color: C.bg,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _PeriodSelector(),
            const SizedBox(height: 20),
            _KpiRow(),
            const SizedBox(height: 20),
            _RevenueChart(),
            const SizedBox(height: 20),
            LayoutBuilder(builder: (ctx, c) {
              if (c.maxWidth < 900) {
                return Column(children: [
                  _PaymentBreakdownCard(),
                  SizedBox(height: 16),
                  _ExpenseBreakdownCard(),
                ]);
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _PaymentBreakdownCard()),
                  SizedBox(width: 16),
                  Expanded(child: _ExpenseBreakdownCard()),
                ],
              );
            }),
            const SizedBox(height: 20),
            LayoutBuilder(builder: (ctx, c) {
              if (c.maxWidth < 900) {
                return Column(children: [
                  _TopProductsCard(),
                  SizedBox(height: 16),
                  _CustomerStatsCard(),
                ]);
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: _TopProductsCard()),
                  SizedBox(width: 16),
                  Expanded(flex: 2, child: _CustomerStatsCard()),
                ],
              );
            }),
          ],
        ),
      ),
    );
  }
}

// ─── Period selector ──────────────────────────────────────────────────────────

class _PeriodSelector extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<ReportController>();
    // ✅ Obx reads ctrl.selectedPeriod.value directly — valid subscription
    return Obx(() => Row(children: [
          Container(
            decoration: BoxDecoration(
              color: C.card,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: C.cardBorder),
            ),
            padding: const EdgeInsets.all(4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: ReportPeriod.values.map((p) {
                final isActive = ctrl.selectedPeriod.value == p;
                return GestureDetector(
                  onTap: () => ctrl.selectedPeriod.value = p,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                    decoration: BoxDecoration(
                      color: isActive ? AppColors.primary : Colors.transparent,
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Text(p.label,
                        style: TextStyle(
                            color: isActive ? Colors.white : C.textSub,
                            fontSize: 12,
                            fontWeight:
                                isActive ? FontWeight.w700 : FontWeight.w400)),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(width: 14),
          if (ctrl.selectedPeriod.value != ReportPeriod.week) ...[
            Container(
              decoration: BoxDecoration(
                color: C.card,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: C.cardBorder),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                _navBtn(Icons.chevron_left_rounded, ctrl.prevPeriod),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Text(ctrl.periodLabel,
                      style: TextStyle(
                          color: C.text,
                          fontSize: 13,
                          fontWeight: FontWeight.w600)),
                ),
                _navBtn(Icons.chevron_right_rounded, ctrl.nextPeriod),
              ]),
            ),
          ] else
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                color: C.card,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: C.cardBorder),
              ),
              child: Text(ctrl.periodLabel,
                  style: TextStyle(
                      color: C.text,
                      fontSize: 13,
                      fontWeight: FontWeight.w600)),
            ),
        ]));
  }

  Widget _navBtn(IconData icon, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: SizedBox(
            width: 34,
            height: 38,
            child: Icon(icon, color: C.textSub, size: 18)),
      );
}

// ─── KPI row ──────────────────────────────────────────────────────────────────

class _KpiRow extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<ReportController>();
    // ✅ LayoutBuilder OUTSIDE Obx — Obx inside builds the reactive cards
    return LayoutBuilder(builder: (ctx, c) {
      final isNarrow = c.maxWidth < 900;
      return Obx(() {
        // ✅ Read .value here so GetX subscribes
        ctrl.selectedPeriod.value;
        ctrl.selectedMonth.value;
        ctrl.selectedYear.value;

        final cards = [
          _KpiCard(
              label: 'Total Revenue',
              value: 'Rs ${_fmt(ctrl.totalRevenue)}',
              icon: Icons.trending_up_rounded,
              color: AppColors.green,
              sub: 'Sales + Kata this period'),
          _KpiCard(
              label: 'Cash Collected',
              value: 'Rs ${_fmt(ctrl.cashRevenue)}',
              icon: Icons.payments_rounded,
              color: AppColors.primary,
              sub: 'Direct cash payments'),
          _KpiCard(
              label: 'Kata (Credit)',
              value: 'Rs ${_fmt(ctrl.kataRevenue)}',
              icon: Icons.book_rounded,
              color: AppColors.orange,
              sub: 'Credit sales this period'),
          _KpiCard(
              label: 'Total Expenses',
              value: 'Rs ${_fmt(ctrl.totalExpenses)}',
              icon: Icons.arrow_downward_rounded,
              color: AppColors.red,
              sub: 'All costs this period'),
          _KpiCard(
              label: 'Net Profit',
              value: 'Rs ${_fmt(ctrl.netProfit)}',
              icon: Icons.account_balance_rounded,
              color: ctrl.netProfit >= 0 ? AppColors.green : AppColors.red,
              sub: '${ctrl.profitMargin.toStringAsFixed(1)}% margin',
              isHighlight: true),
          _KpiCard(
              label: 'Kata Outstanding',
              value: 'Rs ${_fmt(ctrl.totalKataOutstanding)}',
              icon: Icons.warning_amber_rounded,
              color: AppColors.red,
              sub: 'Unpaid credit balance'),
        ];

        if (isNarrow) {
          return Column(children: [
            Row(children: [
              Expanded(child: cards[0]),
              const SizedBox(width: 12),
              Expanded(child: cards[1]),
              const SizedBox(width: 12),
              Expanded(child: cards[2]),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: cards[3]),
              const SizedBox(width: 12),
              Expanded(child: cards[4]),
              const SizedBox(width: 12),
              Expanded(child: cards[5]),
            ]),
          ]);
        }
        return Row(
            children: cards
                .map((card) => Expanded(
                      child: Padding(
                        padding:
                            EdgeInsets.only(right: card == cards.last ? 0 : 12),
                        child: card,
                      ),
                    ))
                .toList());
      });
    });
  }
}

class _KpiCard extends StatelessWidget {
  final String label;
  final String value;
  final String sub;
  final IconData icon;
  final Color color;
  final bool isHighlight;

  _KpiCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.sub = '',
    this.isHighlight = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isHighlight ? color.withOpacity(0.08) : C.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isHighlight ? color.withOpacity(0.35) : C.cardBorder,
          width: isHighlight ? 1.5 : 1,
        ),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
                color: color.withOpacity(0.12),
                borderRadius: BorderRadius.circular(8)),
            child: Icon(icon, color: color, size: 16),
          ),
          const Spacer(),
          if (isHighlight)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                  color: color.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(4)),
              child: Text('NET',
                  style: TextStyle(
                      color: color,
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5)),
            ),
        ]),
        const SizedBox(height: 10),
        Text(value,
            style: TextStyle(
                color: isHighlight ? color : C.text,
                fontSize: 18,
                fontWeight: FontWeight.w800)),
        const SizedBox(height: 2),
        Text(label,
            style: TextStyle(
                color: C.textSub, fontSize: 11, fontWeight: FontWeight.w500)),
        if (sub.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(sub, style: TextStyle(color: C.textMuted, fontSize: 10)),
        ],
      ]),
    );
  }
}

// ─── Revenue chart ────────────────────────────────────────────────────────────

class _RevenueChart extends StatelessWidget {
  _RevenueChart();

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<ReportController>();
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: C.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: C.cardBorder),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('Revenue vs Expenses vs Profit',
              style: TextStyle(
                  color: C.text, fontSize: 14, fontWeight: FontWeight.w700)),
          const Spacer(),
          _legend(AppColors.green, 'Revenue'),
          const SizedBox(width: 14),
          _legend(AppColors.red, 'Expenses'),
          const SizedBox(width: 14),
          _legend(AppColors.primary, 'Profit'),
        ]),
        const SizedBox(height: 4),
        // ✅ Separate Obx for label — reads .value directly
        Obx(() {
          ctrl.selectedPeriod.value;
          ctrl.selectedMonth.value;
          ctrl.selectedYear.value;
          return Text(ctrl.periodLabel,
              style: TextStyle(color: C.textSub, fontSize: 11));
        }),
        const SizedBox(height: 20),
        // ✅ Separate Obx for chart — reads .value then calls chartData
        Obx(() {
          ctrl.selectedPeriod.value;
          ctrl.selectedMonth.value;
          ctrl.selectedYear.value;
          final data = ctrl.chartData;
          return SizedBox(
            height: 220,
            child: CustomPaint(
              painter: _BarChartPainter(data: data),
              child: Container(),
            ),
          );
        }),
      ]),
    );
  }

  Widget _legend(Color color, String label) => Row(children: [
        Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
                color: color, borderRadius: BorderRadius.circular(2))),
        const SizedBox(width: 5),
        Text(label, style: TextStyle(color: C.textSub, fontSize: 11)),
      ]);
}

class _BarChartPainter extends CustomPainter {
  final List<ChartPoint> data;
  _BarChartPainter({required this.data});

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;
    final maxVal = data.fold<double>(
        0, (m, p) => max(m, max(p.revenue, max(p.expenses, p.profit.abs()))));
    if (maxVal == 0) return;

    const leftPad = 55.0, bottomPad = 24.0;
    final chartH = size.height - bottomPad;
    final chartW = size.width - leftPad;
    const ySteps = 5;

    final gridPaint = Paint()
      ..color = C.cardBorder.withOpacity(0.5)
      ..strokeWidth = 0.5;
    final labelStyle = TextStyle(color: C.textSub, fontSize: 10);

    final niceMaxY = ChartUtils.niceMax(maxVal);
    for (int i = 0; i <= ySteps; i++) {
      final y = chartH * (1 - i / ySteps);
      canvas.drawLine(Offset(leftPad, y), Offset(size.width, y), gridPaint);
      final val = niceMaxY * i / ySteps;
      _text(canvas, 'Rs ${ChartUtils.yLabel(val, niceMaxY)}', Offset(0, y - 6),
          labelStyle);
    }

    final gW = chartW / data.length;
    const pad = 8.0, gap = 2.0;
    final barW = (gW - pad * 2 - gap * 2) / 3;

    for (int i = 0; i < data.length; i++) {
      final gX = leftPad + gW * i + pad;
      final p = data[i];
      _bar(canvas, gX, chartH, p.revenue, niceMaxY, const Color(0xFF00C896),
          barW);
      _bar(canvas, gX + barW + gap, chartH, p.expenses, niceMaxY,
          const Color(0xFFFF4D6A), barW);
      _bar(canvas, gX + (barW + gap) * 2, chartH, p.profit < 0 ? 0 : p.profit,
          niceMaxY, const Color(0xFF4F6EF7), barW);
      _text(
          canvas, p.label, Offset(gX + barW - 4, size.height - 14), labelStyle);
    }
  }

  void _bar(Canvas canvas, double x, double chartH, double val, double maxVal,
      Color color, double w) {
    if (val <= 0) return;
    final h = (val / maxVal) * chartH;
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(x, chartH - h, w, h), const Radius.circular(3)),
        Paint()..color = color);
  }

  void _text(Canvas canvas, String text, Offset offset, TextStyle style) {
    final tp = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr)
      ..layout();
    tp.paint(canvas, offset);
  }

  // _k removed — use ChartUtils.yLabel(v, maxVal) instead

  @override
  bool shouldRepaint(covariant CustomPainter old) => true;
}

// ─── Payment breakdown ────────────────────────────────────────────────────────

class _PaymentBreakdownCard extends StatelessWidget {
  _PaymentBreakdownCard();

  static const _icons = <String, IconData>{
    'Cash': Icons.payments_rounded,
    'EasyPaisa': Icons.phone_android_rounded,
    'JazzCash': Icons.circle_rounded,
    'Card': Icons.credit_card_rounded,
    'Bank Transfer': Icons.account_balance_rounded,
    'Online': Icons.language_rounded,
    'Kata': Icons.book_rounded,
  };
  static const _colors = <String, Color>{
    'Cash': Color(0xFF00C896),
    'EasyPaisa': Color(0xFF4F6EF7),
    'JazzCash': Color(0xFFFF8C42),
    'Card': Color(0xFF9B59B6),
    'Bank Transfer': Color(0xFF26A69A),
    'Online': Color(0xFF78909C),
    'Kata': Color(0xFFFF4D6A),
  };

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<ReportController>();
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: C.cardBorder)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Payment Methods',
            style: TextStyle(
                color: C.text, fontSize: 14, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text('How customers paid',
            style: TextStyle(color: C.textSub, fontSize: 11)),
        const SizedBox(height: 16),
        // ✅ Read .value inside Obx before calling computed getter
        Obx(() {
          ctrl.selectedPeriod.value;
          ctrl.selectedMonth.value;
          ctrl.selectedYear.value;
          final breakdown = ctrl.paymentBreakdown;
          final total = breakdown.fold<double>(0, (s, b) => s + b.amount);
          if (breakdown.isEmpty) {
            return Center(
              child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Text('No payment data',
                      style: TextStyle(color: C.textSub, fontSize: 13))),
            );
          }
          return Column(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                height: 10,
                child: Row(
                    children: breakdown.map((b) {
                  final frac = total > 0 ? b.amount / total : 0.0;
                  final color = _colors[b.method] ?? AppColors.primary;
                  return Flexible(
                      flex: (frac * 1000).round(),
                      child: Container(color: color));
                }).toList()),
              ),
            ),
            const SizedBox(height: 16),
            ...breakdown.map((b) {
              final frac = total > 0 ? b.amount / total : 0.0;
              final color = _colors[b.method] ?? AppColors.primary;
              final icon = _icons[b.method] ?? Icons.payments_rounded;
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(children: [
                  Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                          color: color.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(8)),
                      child: Icon(icon, size: 15, color: color)),
                  const SizedBox(width: 10),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Row(children: [
                          Text(b.method,
                              style: TextStyle(
                                  color: C.text,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600)),
                          const Spacer(),
                          Text('Rs ${_fmt(b.amount)}',
                              style: TextStyle(
                                  color: C.text,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700)),
                        ]),
                        const SizedBox(height: 4),
                        Row(children: [
                          Expanded(
                              child: ClipRRect(
                                  borderRadius: BorderRadius.circular(3),
                                  child: LinearProgressIndicator(
                                      value: frac,
                                      minHeight: 4,
                                      backgroundColor: C.cardBorder,
                                      valueColor:
                                          AlwaysStoppedAnimation(color)))),
                          const SizedBox(width: 8),
                          Text('${(frac * 100).toStringAsFixed(0)}%',
                              style: TextStyle(
                                  color: color,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600)),
                          const SizedBox(width: 4),
                          Text('· ${b.count} txns',
                              style:
                                  TextStyle(color: C.textMuted, fontSize: 10)),
                        ]),
                      ])),
                ]),
              );
            }),
          ]);
        }),
      ]),
    );
  }
}

// ─── Expense breakdown ────────────────────────────────────────────────────────

class _ExpenseBreakdownCard extends StatelessWidget {
  _ExpenseBreakdownCard();

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<ReportController>();
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: C.cardBorder)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Expense Breakdown',
            style: TextStyle(
                color: C.text, fontSize: 14, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text('Where the money went',
            style: TextStyle(color: C.textSub, fontSize: 11)),
        const SizedBox(height: 16),
        Obx(() {
          // ✅ Read .value first
          ctrl.selectedPeriod.value;
          ctrl.selectedMonth.value;
          ctrl.selectedYear.value;
          final salary = ctrl.salaryExpenses;
          final bills = ctrl.billExpenses;
          final other = ctrl.otherExpenses;
          final total = salary + bills + other;
          return Column(children: [
            Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              SizedBox(
                width: 100,
                height: 100,
                child: CustomPaint(
                  painter: _DonutPainter(
                    values: [
                      total > 0 ? salary / total : 0,
                      total > 0 ? bills / total : 0,
                      total > 0 ? other / total : 0,
                    ],
                    colors: const [
                      Color(0xFF4F6EF7),
                      Color(0xFFFF8C42),
                      Color(0xFF9B59B6)
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                  child: Column(children: [
                _donutRow('Salary', salary, total, const Color(0xFF4F6EF7)),
                const SizedBox(height: 10),
                _donutRow('Bills', bills, total, const Color(0xFFFF8C42)),
                const SizedBox(height: 10),
                _donutRow('Other', other, total, const Color(0xFF9B59B6)),
              ])),
            ]),
            const SizedBox(height: 16),
            Divider(color: C.cardBorder, height: 1),
            const SizedBox(height: 14),
            _expRow('👨‍💼', 'Salary', salary, total, const Color(0xFF4F6EF7),
                'Staff wages & compensation'),
            _expRow('🧾', 'Bills', bills, total, const Color(0xFFFF8C42),
                'Rent, utilities & services'),
            _expRow('📦', 'Other', other, total, const Color(0xFF9B59B6),
                'Miscellaneous & one-off costs'),
          ]);
        }),
      ]),
    );
  }

  Widget _donutRow(String label, double val, double total, Color color) {
    final pct = total > 0 ? (val / total * 100).toStringAsFixed(0) : '0';
    return Row(children: [
      Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
      const SizedBox(width: 7),
      Expanded(
          child: Text(label, style: TextStyle(color: C.textSub, fontSize: 12))),
      Text('$pct%',
          style: TextStyle(
              color: color, fontSize: 11, fontWeight: FontWeight.w700)),
    ]);
  }

  Widget _expRow(String emoji, String label, double val, double total,
      Color color, String sub) {
    final frac = total > 0 ? val / total : 0.0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(children: [
        Text(emoji, style: const TextStyle(fontSize: 18)),
        const SizedBox(width: 10),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text(label,
                style: TextStyle(
                    color: C.text, fontSize: 12, fontWeight: FontWeight.w600)),
            const Spacer(),
            Text('Rs ${_fmt(val)}',
                style: TextStyle(
                    color: C.text, fontSize: 12, fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 2),
          Text(sub, style: TextStyle(color: C.textMuted, fontSize: 10)),
          const SizedBox(height: 4),
          ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                  value: frac,
                  minHeight: 4,
                  backgroundColor: C.cardBorder,
                  valueColor: AlwaysStoppedAnimation(color))),
        ])),
      ]),
    );
  }
}

class _DonutPainter extends CustomPainter {
  final List<double> values;
  final List<Color> colors;
  _DonutPainter({required this.values, required this.colors});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = min(size.width, size.height) / 2;
    final inner = radius * 0.55;
    var start = -pi / 2;
    for (int i = 0; i < values.length; i++) {
      if (values[i] <= 0) continue;
      final sweep = values[i] * 2 * pi;
      final path = Path()
        ..moveTo(center.dx + inner * cos(start), center.dy + inner * sin(start))
        ..arcTo(Rect.fromCircle(center: center, radius: radius), start, sweep,
            false)
        ..arcTo(Rect.fromCircle(center: center, radius: inner), start + sweep,
            -sweep, false)
        ..close();
      canvas.drawPath(path, Paint()..color = colors[i % colors.length]);
      start += sweep + 0.02;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => true;
}

// ─── Top products ─────────────────────────────────────────────────────────────

class _TopProductsCard extends StatelessWidget {
  _TopProductsCard();

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<ReportController>();
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: C.cardBorder)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('Top Products',
              style: TextStyle(
                  color: C.text, fontSize: 14, fontWeight: FontWeight.w700)),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.12),
                borderRadius: BorderRadius.circular(5)),
            child: const Text('By revenue',
                style: TextStyle(
                    color: AppColors.primary,
                    fontSize: 10,
                    fontWeight: FontWeight.w600)),
          ),
        ]),
        const SizedBox(height: 4),
        Text('Best-selling items this period',
            style: TextStyle(color: C.textSub, fontSize: 11)),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(children: [
            const SizedBox(width: 28),
            _th('Product', flex: 4),
            _th('Qty', flex: 1),
            _th('Revenue', flex: 2),
            _th('Share', flex: 2),
          ]),
        ),
        Divider(color: C.cardBorder, height: 1),
        Obx(() {
          // ✅ Read .value before computed getter
          ctrl.selectedPeriod.value;
          ctrl.selectedMonth.value;
          ctrl.selectedYear.value;
          final products = ctrl.topProducts;
          if (products.isEmpty) {
            return Padding(
                padding: EdgeInsets.all(20),
                child: Center(
                    child: Text('No product data for this period',
                        style: TextStyle(color: C.textSub, fontSize: 13))));
          }
          final maxRev = products.first.revenue;
          return Column(
              children: products.asMap().entries.map((e) {
            final idx = e.key;
            final prod = e.value;
            final frac = maxRev > 0 ? prod.revenue / maxRev : 0.0;
            final rankColors = [
              AppColors.orange,
              C.textSub,
              const Color(0xFF8B6914)
            ];
            final rankColor = idx < 3 ? rankColors[idx] : C.textMuted;
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Row(children: [
                SizedBox(
                    width: 28,
                    child: Text('#${idx + 1}',
                        style: TextStyle(
                            color: rankColor,
                            fontSize: 11,
                            fontWeight: FontWeight.w700))),
                Expanded(
                    flex: 4,
                    child: Text(prod.name,
                        style: TextStyle(
                            color: C.text,
                            fontSize: 12,
                            fontWeight: FontWeight.w500),
                        overflow: TextOverflow.ellipsis)),
                Expanded(
                    flex: 1,
                    child: Text('${prod.qty}',
                        style: TextStyle(color: C.textSub, fontSize: 12))),
                Expanded(
                    flex: 2,
                    child: Text('Rs ${_fmt(prod.revenue)}',
                        style: TextStyle(
                            color: C.text,
                            fontSize: 12,
                            fontWeight: FontWeight.w600))),
                Expanded(
                    flex: 2,
                    child: Row(children: [
                      Expanded(
                          child: ClipRRect(
                              borderRadius: BorderRadius.circular(3),
                              child: LinearProgressIndicator(
                                  value: frac,
                                  minHeight: 5,
                                  backgroundColor: C.cardBorder,
                                  valueColor: AlwaysStoppedAnimation(
                                      AppColors.primary.withOpacity(0.7))))),
                      const SizedBox(width: 6),
                      Text('${(frac * 100).toStringAsFixed(0)}%',
                          style: TextStyle(color: C.textSub, fontSize: 10)),
                    ])),
              ]),
            );
          }).toList());
        }),
      ]),
    );
  }

  Widget _th(String label, {int flex = 1}) => Expanded(
      flex: flex,
      child: Text(label,
          style: TextStyle(
              color: C.textSub, fontSize: 10, fontWeight: FontWeight.w600)));
}

// ─── Customer stats ───────────────────────────────────────────────────────────

class _CustomerStatsCard extends StatelessWidget {
  _CustomerStatsCard();

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<ReportController>();
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: C.cardBorder)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Customer Overview',
            style: TextStyle(
                color: C.text, fontSize: 14, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text('Activity & credit status',
            style: TextStyle(color: C.textSub, fontSize: 11)),
        const SizedBox(height: 16),
        Obx(() {
          // ✅ Read Rx values — no private field access from view
          ctrl.selectedPeriod.value;
          ctrl.selectedMonth.value;
          ctrl.selectedYear.value;
          final topC = ctrl.topCustomer;
          final overdue = ctrl.overdueKataCustomers;

          return Column(children: [
            Row(children: [
              _statBox('Active\nCustomers', '${ctrl.activeCustomers}',
                  AppColors.green),
              const SizedBox(width: 10),
              _statBox('New This\nPeriod', '${ctrl.newCustomers}',
                  AppColors.primary),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              _statBox('Total Kata\nDue',
                  'Rs ${_fmt(ctrl.totalKataOutstanding)}', AppColors.red),
              const SizedBox(width: 10),
              // ✅ Use kataCustomerCount — a public getter, not _customers
              _statBox('Customers\nWith Kata', '${ctrl.kataCustomerCount}',
                  AppColors.orange),
            ]),
            const SizedBox(height: 16),
            Divider(color: C.cardBorder, height: 1),
            const SizedBox(height: 14),

            if (topC != null) ...[
              Text('TOP CUSTOMER',
                  style: TextStyle(
                      color: C.textSub,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.8)),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                    color: C.bg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: C.cardBorder)),
                child: Row(children: [
                  Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                          color: AppColors.primary.withOpacity(0.15),
                          shape: BoxShape.circle),
                      child: Center(
                          child: Text(topC.initials,
                              style: const TextStyle(
                                  color: AppColors.primary,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700)))),
                  const SizedBox(width: 12),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Text(topC.name,
                            style: TextStyle(
                                color: C.text,
                                fontSize: 13,
                                fontWeight: FontWeight.w600)),
                        Text(topC.phone,
                            style: TextStyle(color: C.textSub, fontSize: 11)),
                      ])),
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text('Rs ${_fmt(topC.totalSpent)}',
                        style: const TextStyle(
                            color: AppColors.green,
                            fontSize: 13,
                            fontWeight: FontWeight.w700)),
                    Text('${topC.totalVisits} visits',
                        style: TextStyle(color: C.textMuted, fontSize: 10)),
                  ]),
                ]),
              ),
            ],

            const SizedBox(height: 14),
            Divider(color: C.cardBorder, height: 1),
            const SizedBox(height: 14),
            Text('OVERDUE KATA',
                style: TextStyle(
                    color: C.textSub,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.8)),
            const SizedBox(height: 10),
            // ✅ Use overdueKataCustomers — public getter from controller
            ...overdue.map((c) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(children: [
                    Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                            color: AppColors.red.withOpacity(0.1),
                            shape: BoxShape.circle),
                        child: Center(
                            child: Text(c.initials,
                                style: const TextStyle(
                                    color: AppColors.red,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700)))),
                    const SizedBox(width: 8),
                    Expanded(
                        child: Text(c.name,
                            style: TextStyle(color: C.text, fontSize: 12))),
                    Text('Rs ${_fmt(c.kataBalance)}',
                        style: const TextStyle(
                            color: AppColors.red,
                            fontSize: 12,
                            fontWeight: FontWeight.w700)),
                  ]),
                )),
          ]);
        }),
      ]),
    );
  }

  Widget _statBox(String label, String value, Color color) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
          decoration: BoxDecoration(
              color: color.withOpacity(0.07),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: color.withOpacity(0.2))),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(value,
                style: TextStyle(
                    color: color, fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 2),
            Text(label,
                style: TextStyle(
                    color: C.textSub,
                    fontSize: 10,
                    fontWeight: FontWeight.w500)),
          ]),
        ),
      );
}

// ─── Helper ───────────────────────────────────────────────────────────────────

String _fmt(double v) {
  if (v >= 1000)
    return '${v ~/ 1000},${(v % 1000).toStringAsFixed(0).padLeft(3, '0')}';
  return v.toStringAsFixed(0);
}
