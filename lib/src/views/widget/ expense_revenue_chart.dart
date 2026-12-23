import 'dart:math';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:posora/src/controllers/dashboard_controller.dart';

import 'package:posora/src/theme/ai_app_theme.dart';
import 'package:posora/utils/chart_utils.dart';

class ExpenseRevenueChart extends StatelessWidget {
  ExpenseRevenueChart({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<DashboardController>();
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: C.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: C.cardBorder),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('Revenue vs Expenses',
              style: TextStyle(
                  color: C.text, fontSize: 14, fontWeight: FontWeight.w600)),
          Row(children: [
            _legend(const Color(0xFF4F6EF7), 'Revenue'),
            const SizedBox(width: 14),
            _legend(const Color(0xFFFF4D6A), 'Expenses'),
          ]),
        ]),
        const SizedBox(height: 20),
        Obx(() {
          final data = ctrl.weeklyExpenseData.toList();
          return SizedBox(
            height: 160,
            child: data.isEmpty
                ? Center(
                    child: Text('No data yet',
                        style: TextStyle(color: C.textSub, fontSize: 12)))
                : CustomPaint(
                    painter: _BarPainter(data: data),
                    child: const SizedBox.expand(),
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

class _BarPainter extends CustomPainter {
  final List<Map<String, dynamic>> data;
  _BarPainter({required this.data});

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;

    double rev(int i) => (data[i]['revenue'] as num? ?? 0).toDouble();
    double exp(int i) => (data[i]['expense'] as num? ?? 0).toDouble();
    String week(int i) => data[i]['week'] as String? ?? 'W${i + 1}';

    // Dynamic max
    final rawMax = data
        .map((d) => max((d['revenue'] as num? ?? 0).toDouble(),
            (d['expense'] as num? ?? 0).toDouble()))
        .fold<double>(0, max);
    if (rawMax == 0) return;
    final niceMax = ChartUtils.niceMax(rawMax);

    const leftPad = 46.0;
    const botPad = 22.0;
    final chartH = size.height - botPad;
    final chartW = size.width - leftPad;
    const ySteps = 5;

    final labelStyle = TextStyle(color: C.textSub, fontSize: 9);

    // Grid + Y labels — DYNAMIC
    final gridPaint = Paint()
      ..color = C.cardBorder.withOpacity(0.5)
      ..strokeWidth = 0.5;

    for (int i = 0; i <= ySteps; i++) {
      final y = chartH * (1 - i / ySteps);
      canvas.drawLine(Offset(leftPad, y), Offset(size.width, y), gridPaint);
      final val = niceMax * i / ySteps;
      _text(canvas, 'Rs ${ChartUtils.yLabel(val, niceMax)}', Offset(0, y - 6),
          labelStyle);
    }

    // Bars
    final gW = chartW / data.length;
    const pad = 10.0;
    const gap = 3.0;
    final bW = (gW - pad * 2 - gap) / 2;

    for (int i = 0; i < data.length; i++) {
      final gX = leftPad + gW * i + pad;

      // Revenue
      final rH = (rev(i) / niceMax) * chartH;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(gX, chartH - rH, bW, rH), const Radius.circular(3)),
        Paint()..color = const Color(0xFF4F6EF7),
      );

      // Expense
      if (exp(i) > 0) {
        final eH = (exp(i) / niceMax) * chartH;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(gX + bW + gap, chartH - eH, bW, eH),
              const Radius.circular(3)),
          Paint()..color = const Color(0xFFFF4D6A),
        );
      }

      // X label
      _text(canvas, week(i), Offset(gX + bW / 2 - 6, size.height - 14),
          labelStyle);
    }
  }

  void _text(Canvas canvas, String t, Offset o, TextStyle style) {
    (TextPainter(
      text: TextSpan(text: t, style: style),
      textDirection: TextDirection.ltr,
    )..layout())
        .paint(canvas, o);
  }

  @override
  bool shouldRepaint(covariant CustomPainter _) => true;
}
