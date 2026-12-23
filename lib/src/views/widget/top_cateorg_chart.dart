import 'dart:math';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:posora/src/controllers/dashboard_controller.dart';
import 'package:posora/src/theme/ai_app_theme.dart';

class TopCategoriesChart extends StatelessWidget {
  TopCategoriesChart({super.key});

  static const List<Color> _colors = [
    AppColors.catGroceries,
    AppColors.catBeverages,
    AppColors.catSnacks,
    AppColors.catOther,
  ];

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<DashboardController>();

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: C.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: C.cardBorder, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Top Categories',
            style: TextStyle(
              color: C.text,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'By revenue share',
            style: TextStyle(color: C.textSub, fontSize: 11),
          ),
          const SizedBox(height: 12),
          // Legend
          Obx(() {
            final cats = ctrl.categories;
            final keys = cats.keys.toList();
            return Wrap(
              spacing: 12,
              runSpacing: 4,
              children: List.generate(keys.length, (i) {
                final pct = (cats[keys[i]]! * 100).toStringAsFixed(0);
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: _colors[i % _colors.length],
                          shape: BoxShape.rectangle,
                          borderRadius: BorderRadius.circular(2),
                        )),
                    const SizedBox(width: 4),
                    Text(
                      '${keys[i]} $pct%',
                      style: TextStyle(
                          color: C.textSub, fontSize: 10),
                    ),
                  ],
                );
              }),
            );
          }),
          const SizedBox(height: 16),
          Obx(() {
            final cats = ctrl.categories;
            return Center(
              child: SizedBox(
                width: 140,
                height: 140,
                child: CustomPaint(
                  painter: _DonutPainter(
                    values: cats.values.toList(),
                    colors: _colors,
                  ),
                ),
              ),
            );
          }),
        ],
      ),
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
    final innerRadius = radius * 0.55;

    double startAngle = -pi / 2;
    for (int i = 0; i < values.length; i++) {
      final sweepAngle = values[i] * 2 * pi;
      final paint = Paint()
        ..color = colors[i % colors.length]
        ..style = PaintingStyle.fill;

      final path = Path()
        ..moveTo(center.dx + innerRadius * cos(startAngle),
            center.dy + innerRadius * sin(startAngle))
        ..arcTo(Rect.fromCircle(center: center, radius: radius), startAngle,
            sweepAngle, false)
        ..arcTo(Rect.fromCircle(center: center, radius: innerRadius),
            startAngle + sweepAngle, -sweepAngle, false)
        ..close();

      canvas.drawPath(path, paint);

      // Gap between slices
      startAngle += sweepAngle + 0.02;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
