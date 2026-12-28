// lib/src/views/product/product_settings_tab.dart
//
// Products → Settings
//   • Labels & colours — label design, label setup, the colour list
//   • Barcodes         — every article, old → new barcode conversion
//
// (These used to be crowded into the app Settings screen.)

import 'package:flutter/material.dart';

import 'package:posora/src/theme/ai_app_theme.dart';
import 'package:posora/src/views/product/barcodes_screen.dart';
import 'package:posora/src/views/settings/barcode_settings_section.dart';

class ProductSettingsTab extends StatefulWidget {
  const ProductSettingsTab({super.key});

  @override
  State<ProductSettingsTab> createState() => _ProductSettingsTabState();
}

class _ProductSettingsTabState extends State<ProductSettingsTab> {
  int _page = 0; // 0 = labels & colours, 1 = barcodes

  Widget _pill(String label, IconData icon, int index) {
    final on = _page == index;
    return GestureDetector(
      onTap: () => setState(() => _page = index),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: on ? AppColors.primary.withOpacity(0.14) : C.card,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
              color: on ? AppColors.primary : C.cardBorder,
              width: on ? 1.5 : 1),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 15, color: on ? AppColors.primary : C.textSub),
          const SizedBox(width: 7),
          Text(label,
              style: TextStyle(
                  color: on ? AppColors.primary : C.textSub,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 14, 24, 10),
        child: Row(children: [
          _pill('Labels & colours', Icons.palette_rounded, 0),
          const SizedBox(width: 8),
          _pill('Barcodes (old → new)', Icons.qr_code_2_rounded, 1),
        ]),
      ),
      Expanded(
        child: _page == 0
            ? SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 4, 24, 40),
                child: BarcodeSettingsSection(
                    onOpenBarcodes: () => setState(() => _page = 1)),
              )
            : const BarcodesScreen(embedded: true),
      ),
    ]);
  }
}
