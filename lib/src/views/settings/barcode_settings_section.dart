// lib/src/views/settings/barcode_settings_section.dart
//
// Settings → Barcodes & Labels
//   • Label design  — pick one of 13 designs (drawn with a sample shoe).
//                     Printing always uses this one.
//   • Label setup   — default label size, show price, show store name.
//   • Colour list   — the colours that drop down while entering a product,
//                     with the 2 letters used in the barcode. Add / edit /
//                     delete here; a new colour typed on a product is added
//                     automatically.
//   • Barcodes      — open the Barcodes screen (convert old barcodes).

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:posora/src/services/colour_code_service.dart';
import 'package:posora/src/services/label_service.dart';
import 'package:posora/src/theme/ai_app_theme.dart';
import 'package:posora/src/views/product/barcodes_screen.dart';
import 'package:posora/src/views/stock/label_design_picker.dart';

class BarcodeSettingsSection extends StatefulWidget {
  /// Called by the "Open Barcodes" button (the Products → Settings tab
  /// switches to its Barcodes page). Null = open the full-screen version.
  final VoidCallback? onOpenBarcodes;
  const BarcodeSettingsSection({super.key, this.onOpenBarcodes});

  @override
  State<BarcodeSettingsSection> createState() => _BarcodeSettingsSectionState();
}

class _BarcodeSettingsSectionState extends State<BarcodeSettingsSection> {
  final labels = LabelService.instance;
  final colours = ColourCodeService.instance;

  late LabelDesign _design = labels.currentDesign;
  late LabelLayout _layout = labels.defaultLayout;
  late bool _showPrice = labels.defaultShowPrice;
  late bool _showStore = labels.defaultShowStore;
  late int _dpi = labels.printerDpi;

  final _newName = TextEditingController();
  final _newCode = TextEditingController();

  @override
  void dispose() {
    _newName.dispose();
    _newCode.dispose();
    super.dispose();
  }

  LayoutChoice get _choice => LayoutChoice(
      layout: _layout, showPrice: _showPrice, showStore: _showStore);

  Widget _card(Widget child) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: C.cardBorder),
        ),
        child: child,
      );

  Widget _title(String t, String sub) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t,
            style: TextStyle(
                color: C.text, fontSize: 14, fontWeight: FontWeight.w800)),
        const SizedBox(height: 2),
        Text(sub, style: TextStyle(color: C.textSub, fontSize: 12)),
        const SizedBox(height: 12),
      ]);

  Widget _chip(String label, bool on, VoidCallback tap) => GestureDetector(
        onTap: tap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: on ? AppColors.primary.withOpacity(0.15) : C.bg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
                color: on ? AppColors.primary : C.cardBorder,
                width: on ? 1.5 : 1),
          ),
          child: Text(label,
              style: TextStyle(
                  color: on ? AppColors.primary : C.textSub,
                  fontSize: 12,
                  fontWeight: on ? FontWeight.w600 : FontWeight.w400)),
        ),
      );

  Future<void> _addColour() async {
    final name = _newName.text.trim();
    if (name.isEmpty) return;
    await colours.add(name, code: _newCode.text);
    _newName.clear();
    _newCode.clear();
  }

  Future<void> _editCode(ColourEntry e) async {
    final c = TextEditingController(text: e.code);
    final ok = await Get.dialog<bool>(AlertDialog(
      backgroundColor: C.card,
      title: Text('Code for ${e.name}',
          style: TextStyle(color: C.text, fontSize: 15)),
      content: SizedBox(
        width: 260,
        child: TextField(
          controller: c,
          autofocus: true,
          maxLength: 3,
          textCapitalization: TextCapitalization.characters,
          style: TextStyle(color: C.text),
          decoration: const InputDecoration(
              helperText: '2 letters used in the barcode, e.g. GY'),
          onSubmitted: (_) => Get.back(result: true),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Get.back(result: false),
            child: const Text('Cancel')),
        ElevatedButton(
            onPressed: () => Get.back(result: true),
            child: const Text('Save')),
      ],
    ));
    if (ok == true) await colours.setCode(e.name, c.text);
    c.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.12),
              borderRadius: BorderRadius.circular(9)),
          child: const Icon(Icons.qr_code_2_rounded,
              size: 18, color: AppColors.primary),
        ),
        const SizedBox(width: 12),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Barcodes & Labels',
              style: TextStyle(
                  color: C.text, fontSize: 16, fontWeight: FontWeight.w800)),
          Text('Label design, label setup and the colour list',
              style: TextStyle(color: C.textSub, fontSize: 12)),
        ]),
      ]),
      const SizedBox(height: 14),

      // ── Label setup ──────────────────────────────────────────────────
      _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _title('Label setup', 'Used every time you print labels.'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final l in LabelLayout.values.where((l) => l != LabelLayout.custom))
            _chip(l.label, _layout == l, () {
              setState(() => _layout = l);
              labels.saveDefaults(layout: l);
            }),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
              child: Text('Show the price on the label',
                  style: TextStyle(color: C.text, fontSize: 13))),
          Switch(
              value: _showPrice,
              activeColor: AppColors.primary,
              onChanged: (v) {
                setState(() => _showPrice = v);
                labels.saveDefaults(showPrice: v);
              }),
        ]),
        Row(children: [
          Expanded(
              child: Text('Show the store name on the label',
                  style: TextStyle(color: C.text, fontSize: 13))),
          Switch(
              value: _showStore,
              activeColor: AppColors.primary,
              onChanged: (v) {
                setState(() => _showStore = v);
                labels.saveDefaults(showStore: v);
              }),
        ]),
      ])),
      const SizedBox(height: 14),

      // ── Label printer (scanning) ─────────────────────────────────────
      _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _title('Label printer',
            'The barcode bars are drawn to match the printer so the scanner can read them. Most label printers are 203 dpi - leave it, and change to 300 only if the printer says 300 dpi.'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          _chip('203 dpi (most printers)', _dpi == 203, () {
            setState(() => _dpi = 203);
            labels.saveDefaults(dpi: 203);
          }),
          _chip('300 dpi', _dpi == 300, () {
            setState(() => _dpi = 300);
            labels.saveDefaults(dpi: 300);
          }),
        ]),
        const SizedBox(height: 10),
        Text(
            'In the print window choose the real label size (for example 50 x 30 mm) and "Actual size" / 100% - never "Fit to page". '
            'If the print is light, raise the printer darkness and lower its speed in the printer settings.',
            style: TextStyle(color: C.textMuted, fontSize: 11.5)),
        const SizedBox(height: 10),
        ElevatedButton.icon(
          onPressed: labels.printTestLabel,
          icon: const Icon(Icons.print_rounded, size: 16),
          label: const Text('Print test label (2 labels)'),
          style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white),
        ),
      ])),
      const SizedBox(height: 14),

      // ── Label design ─────────────────────────────────────────────────
      _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _title('Label design',
            'Tap the design you want. Printing uses it every time — nothing to choose at the printer.'),
        LabelDesignGrid(
          selected: _design,
          choice: _choice,
          onSelect: (d) {
            setState(() => _design = d);
            labels.setDesign(d);
          },
        ),
      ])),
      const SizedBox(height: 14),

      // ── Colour list ──────────────────────────────────────────────────
      _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _title('Colour list',
            'These colours drop down when you enter a product. The 2 letters go into the barcode (Grey → GY).'),
        Row(children: [
          Expanded(
            flex: 3,
            child: TextField(
              controller: _newName,
              style: TextStyle(color: C.text, fontSize: 13),
              decoration: const InputDecoration(
                  hintText: 'New colour, e.g. Dark Green', isDense: true),
              onSubmitted: (_) => _addColour(),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 90,
            child: TextField(
              controller: _newCode,
              maxLength: 3,
              textCapitalization: TextCapitalization.characters,
              style: TextStyle(color: C.text, fontSize: 13),
              decoration: const InputDecoration(
                  hintText: 'Code', counterText: '', isDense: true),
              onSubmitted: (_) => _addColour(),
            ),
          ),
          const SizedBox(width: 10),
          ElevatedButton.icon(
            onPressed: _addColour,
            icon: const Icon(Icons.add_rounded, size: 16),
            label: const Text('Add'),
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white),
          ),
        ]),
        const SizedBox(height: 4),
        Text('Leave the code empty to make it from the name.',
            style: TextStyle(color: C.textMuted, fontSize: 11)),
        const SizedBox(height: 10),
        Obx(() {
          final list = colours.entries;
          if (list.isEmpty) {
            return Text('No colours yet.',
                style: TextStyle(color: C.textSub, fontSize: 12));
          }
          return Wrap(spacing: 8, runSpacing: 8, children: [
            for (final e in list)
              Container(
                padding: const EdgeInsets.fromLTRB(10, 4, 4, 4),
                decoration: BoxDecoration(
                  color: C.bg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: C.cardBorder),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(e.name,
                      style: TextStyle(
                          color: C.text,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600)),
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: () => _editCode(e),
                    borderRadius: BorderRadius.circular(5),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                          color: colours.codeUsedByOther(e.name, e.code)
                              ? AppColors.orange.withOpacity(0.18)
                              : AppColors.primary.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(5)),
                      child: Text(e.code,
                          style: TextStyle(
                              color: colours.codeUsedByOther(e.name, e.code)
                                  ? AppColors.orange
                                  : AppColors.primary,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              fontFamily: 'monospace')),
                    ),
                  ),
                  InkWell(
                    onTap: () => colours.remove(e.name),
                    borderRadius: BorderRadius.circular(5),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(Icons.close_rounded,
                          size: 14, color: C.textMuted),
                    ),
                  ),
                ]),
              ),
          ]);
        }),
        const SizedBox(height: 6),
        Text('Tap a code to change it. An orange code is used by two colours.',
            style: TextStyle(color: C.textMuted, fontSize: 11)),
      ])),
      const SizedBox(height: 14),

      // ── Barcodes screen ──────────────────────────────────────────────
      _card(Row(children: [
        Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Barcodes',
              style: TextStyle(
                  color: C.text, fontSize: 14, fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text('See every article with its colours and sizes, and convert old '
              'barcodes to the new 12341234-GY-31 format.',
              style: TextStyle(color: C.textSub, fontSize: 12)),
        ])),
        const SizedBox(width: 12),
        ElevatedButton.icon(
          onPressed: widget.onOpenBarcodes ??
              () => Get.to(() => const BarcodesScreen()),
          icon: const Icon(Icons.open_in_new_rounded, size: 16),
          label: const Text('Open Barcodes'),
          style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white),
        ),
      ])),
    ]);
  }
}
