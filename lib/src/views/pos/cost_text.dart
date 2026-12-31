// lib/src/views/pos/cost_text.dart
//
// The cost (purchase) price on the POS, one small quiet text.
//   • price code ON  -> the private code (e.g. BKEE), thin and see-through
//   • price code OFF -> the real cost number, even thinner and fainter, so
//                       only the person at the screen notices it
// No title, so a customer cannot tell what the number is.

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:posora/src/services/price_code_service.dart';
import 'package:posora/src/theme/ai_app_theme.dart';

class CostText extends StatelessWidget {
  final double cost;
  final double size;
  const CostText(this.cost, {super.key, this.size = 13});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final svc = PriceCodeService.instance;
      final t = svc.costText(cost);
      if (t.isEmpty) return const SizedBox.shrink();
      final isCode = svc.enabled.value;
      // Faint and thin on purpose: readable for the person at the screen,
      // easy to miss for anyone else.
      return Text(t,
          maxLines: 1,
          style: TextStyle(
              color: C.textSub.withOpacity(isCode ? 0.7 : 0.5),
              fontSize: size,
              fontWeight: isCode ? FontWeight.w400 : FontWeight.w300,
              letterSpacing: isCode ? 1 : 0));
    });
  }
}
