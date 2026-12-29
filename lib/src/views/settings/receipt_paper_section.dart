// lib/src/views/settings/receipt_paper_section.dart
//
// Settings → POS Settings → Receipt printer.
// Fixes receipts that are cut on the right or at the bottom.

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:posora/src/services/receipt_paper_service.dart';
import 'package:posora/src/theme/ai_app_theme.dart';
import 'package:posora/src/utils/recipe_services.dart';

class ReceiptPaperSection extends StatelessWidget {
  const ReceiptPaperSection({super.key});

  @override
  Widget build(BuildContext context) {
    final svc = ReceiptPaperService.instance;
    return Container(
      margin: const EdgeInsets.only(top: 6, bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: C.bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: C.cardBorder),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.receipt_long_rounded, size: 16, color: C.textSub),
          const SizedBox(width: 10),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text('Receipt printer',
                    style: TextStyle(
                        color: C.text,
                        fontSize: 13,
                        fontWeight: FontWeight.w500)),
                Text(
                    'If the right side of the receipt (amounts) or the last line is '
                    'cut, press "Print test page" and adjust. Saved on this computer only.',
                    style: TextStyle(color: C.textMuted, fontSize: 11)),
              ])),
          TextButton(
              onPressed: svc.resetAll, child: const Text('Reset to default')),
        ]),
        const SizedBox(height: 10),
        Obx(() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text('Paper width',
                    style: TextStyle(color: C.text, fontSize: 12.5)),
                const Spacer(),
                _choice('58 mm', svc.paperMm.value == 58, () => svc.setPaper(58)),
                const SizedBox(width: 8),
                _choice('80 mm', svc.paperMm.value == 80, () => svc.setPaper(80)),
              ]),
              const SizedBox(height: 10),
              _stepper(
                  'Side margin (each side)',
                  'More = narrower text. Raise it if the right side is cut.',
                  '${svc.sideMargin.value} pt',
                  () => svc.setMargin(svc.sideMargin.value - 2),
                  () => svc.setMargin(svc.sideMargin.value + 2)),
              const SizedBox(height: 8),
              _stepper(
                  'Blank paper at the bottom',
                  'More = the cutter cuts lower. Raise it if the last line is cut.',
                  '${svc.bottomFeed.value} pt',
                  () => svc.setFeed(svc.bottomFeed.value - 6),
                  () => svc.setFeed(svc.bottomFeed.value + 6)),
            ])),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white),
            onPressed: () => ReceiptService.instance.printTestPage(),
            icon: const Icon(Icons.print_rounded, size: 16),
            label: const Text('Print test page'),
          ),
        ),
      ]),
    );
  }

  Widget _choice(String label, bool on, VoidCallback tap) => GestureDetector(
        onTap: tap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: on ? AppColors.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: on ? AppColors.primary : C.cardBorder),
          ),
          child: Text(label,
              style: TextStyle(
                  color: on ? Colors.white : C.text,
                  fontSize: 12,
                  fontWeight: FontWeight.w600)),
        ),
      );

  Widget _stepper(String title, String sub, String value, VoidCallback minus,
          VoidCallback plus) =>
      Row(children: [
        Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: TextStyle(color: C.text, fontSize: 12.5)),
          Text(sub, style: TextStyle(color: C.textMuted, fontSize: 10.5)),
        ])),
        IconButton(
            onPressed: minus,
            icon: Icon(Icons.remove_circle_outline_rounded, color: C.textSub)),
        SizedBox(
            width: 56,
            child: Text(value,
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: C.text, fontSize: 13, fontWeight: FontWeight.w700))),
        IconButton(
            onPressed: plus,
            icon: Icon(Icons.add_circle_outline_rounded, color: C.textSub)),
      ]);
}
