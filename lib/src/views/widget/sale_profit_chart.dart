import 'dart:math';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:posora/src/controllers/dashboard_controller.dart';

import 'package:posora/src/theme/ai_app_theme.dart';
import 'package:posora/utils/chart_utils.dart' show ChartUtils;

class SalesProfitChart extends StatelessWidget {
  SalesProfitChart({super.key});

  static const _revColor = Color(0xFF4F6EF7);
  static const _profitColor = Color(0xFF00C896);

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
        Row(children: [
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Sales & Profit — Last 7 Days',
                  style: TextStyle(
                      color: C.text,
                      fontSize: 14,
                      fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text('Revenue vs Net Profit in PKR',
                  style: TextStyle(color: C.textSub, fontSize: 11)),
            ]),
          ),
          _legend(_revColor, 'Revenue'),
          const SizedBox(width: 16),
          _legend(_profitColor, 'Profit', dashed: true),
        ]),
        const SizedBox(height: 20),
        Obx(() {
          final data = ctrl.weeklySalesData.toList();
          return SizedBox(
            height: 180,
            child: data.isEmpty
                ? Center(
                    child: Text('No sales data yet',
                        style: TextStyle(color: C.textSub, fontSize: 12)))
                : CustomPaint(
                    painter: _LinePainter(data: data),
                    child: const SizedBox.expand(),
                  ),
          );
        }),
      ]),
    );
  }

  Widget _legend(Color color, String label, {bool dashed = false}) =>
      Row(children: [
        SizedBox(
          width: 24,
          child: CustomPaint(
            size: const Size(24, 2),
            painter: _LegendLine(color: color, dashed: dashed),
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: TextStyle(color: C.textSub, fontSize: 11)),
      ]);
}

class _LegendLine extends CustomPainter {
  final Color color;
  final bool dashed;
  _LegendLine({required this.color, required this.dashed});

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    if (dashed) {
      double x = 0;
      while (x < size.width) {
        canvas.drawLine(Offset(x, 1), Offset(x + 4, 1), p);
        x += 7;
      }
    } else {
      canvas.drawLine(Offset(0, 1), Offset(size.width, 1), p);
    }
  }

  @override
  bool shouldRepaint(_) => false;
}

class _LinePainter extends CustomPainter {
  final List<Map<String, dynamic>> data;
  _LinePainter({required this.data});

  static const _revColor = Color(0xFF4F6EF7);
  static const _profitColor = Color(0xFF00C896);

  double _rev(int i) => (data[i]['revenue'] as num? ?? 0).toDouble();
  double _profit(int i) => (data[i]['profit'] as num? ?? 0).toDouble();
  String _day(int i) => data[i]['day'] as String? ?? '';

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;

    // DYNAMIC max — based on actual data
    final rawMax = List.generate(data.length, _rev).fold<double>(0, max);
    if (rawMax == 0) return;
    final niceMax = ChartUtils.niceMax(rawMax);

    const hPad = 46.0;
    const vPad = 10.0;
    final chartW = size.width - hPad;
    final chartH = size.height - vPad * 2 - 22;
    const ySteps = 5;

    final labelStyle = TextStyle(color: C.textSub, fontSize: 9);

    // Grid + Y labels — DYNAMIC
    final gridPaint = Paint()
      ..color = C.cardBorder.withOpacity(0.5)
      ..strokeWidth = 0.5;

    for (int i = 0; i <= ySteps; i++) {
      final y = vPad + chartH * (1 - i / ySteps);
      canvas.drawLine(Offset(hPad, y), Offset(size.width, y), gridPaint);
      final val = niceMax * i / ySteps;
      _text(canvas, 'Rs ${ChartUtils.yLabel(val, niceMax)}', Offset(0, y - 5),
          labelStyle);
    }

    // X step
    final xStep = data.length > 1 ? chartW / (data.length - 1) : chartW;

    // X labels
    for (int i = 0; i < data.length; i++) {
      _text(canvas, _day(i), Offset(hPad + xStep * i - 10, size.height - 14),
          labelStyle);
    }

    double yPos(double v) =>
        vPad + chartH * (1 - (v / niceMax).clamp(0.0, 1.0));

    // Revenue area fill
    final areaPath = Path();
    for (int i = 0; i < data.length; i++) {
      final x = hPad + xStep * i;
      final y = yPos(_rev(i));
      i == 0 ? areaPath.moveTo(x, y) : areaPath.lineTo(x, y);
    }
    areaPath
      ..lineTo(hPad + xStep * (data.length - 1), vPad + chartH)
      ..lineTo(hPad, vPad + chartH)
      ..close();
    canvas.drawPath(
      areaPath,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x334F6EF7), Color(0x014F6EF7)],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );

    // Revenue line
    final revPath = Path();
    for (int i = 0; i < data.length; i++) {
      final x = hPad + xStep * i;
      final y = yPos(_rev(i));
      i == 0 ? revPath.moveTo(x, y) : revPath.lineTo(x, y);
    }
    canvas.drawPath(
      revPath,
      Paint()
        ..color = _revColor
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    // Revenue dots
    for (int i = 0; i < data.length; i++) {
      canvas.drawCircle(
        Offset(hPad + xStep * i, yPos(_rev(i))),
        3,
        Paint()..color = _revColor,
      );
    }

    // Profit dashed line
    final profitPaint = Paint()
      ..color = _profitColor
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    for (int i = 0; i < data.length - 1; i++) {
      _dashed(
        canvas,
        Offset(hPad + xStep * i, yPos(_profit(i))),
        Offset(hPad + xStep * (i + 1), yPos(_profit(i + 1))),
        profitPaint,
      );
    }

    // Profit dots
    for (int i = 0; i < data.length; i++) {
      canvas.drawCircle(
        Offset(hPad + xStep * i, yPos(_profit(i))),
        2.5,
        Paint()..color = _profitColor,
      );
    }
  }

  void _dashed(Canvas canvas, Offset p1, Offset p2, Paint paint) {
    final dx = p2.dx - p1.dx, dy = p2.dy - p1.dy;
    final dist = sqrt(dx * dx + dy * dy);
    double drawn = 0;
    bool drawing = true;
    while (drawn < dist) {
      final end = min(drawn + (drawing ? 5.0 : 3.0), dist);
      if (drawing) {
        canvas.drawLine(
          Offset(p1.dx + dx * drawn / dist, p1.dy + dy * drawn / dist),
          Offset(p1.dx + dx * end / dist, p1.dy + dy * end / dist),
          paint,
        );
      }
      drawn = end;
      drawing = !drawing;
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
