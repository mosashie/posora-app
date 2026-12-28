// lib/src/views/product/print_labels_dialog.dart
//
// "Print barcode labels" dialog: choose how many copies, which label size,
// what to show — then Print or Save as PDF.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import 'package:posora/src/services/label_service.dart';
import 'package:posora/src/views/stock/label_design_picker.dart';
import 'package:posora/src/theme/ai_app_theme.dart';

Future<void> showPrintLabelsDialog({
  required String name,
  required double price,
  required String unit,
  required String barcode,
  String article = '',
  String color = '',
  String size = '',
  int initialCopies = 1,
}) =>
    Get.dialog(
      _PrintLabelsDialog(
          name: name,
          price: price,
          unit: unit,
          barcode: barcode,
          article: article,
          color: color,
          size: size,
          initialCopies: initialCopies),
      barrierDismissible: true,
    );

class _PrintLabelsDialog extends StatefulWidget {
  final String name;
  final double price;
  final String unit;
  final String barcode;
  final String article;
  final String color;
  final String size;
  final int initialCopies;
  const _PrintLabelsDialog({
    required this.name,
    required this.price,
    required this.unit,
    required this.barcode,
    this.article = '',
    this.color = '',
    this.size = '',
    this.initialCopies = 1,
  });

  @override
  State<_PrintLabelsDialog> createState() => _PrintLabelsDialogState();
}

class _PrintLabelsDialogState extends State<_PrintLabelsDialog> {
  late final _copiesCtrl = TextEditingController(
      text: widget.initialCopies.clamp(1, 1000).toString());
  LabelLayout _layout = LabelService.instance.defaultLayout;
  final LabelDesign _design = LabelService.instance.currentDesign;
  bool _showPrice = LabelService.instance.defaultShowPrice;
  bool _showStore = LabelService.instance.defaultShowStore;
  bool _busy = false;

  @override
  void dispose() {
    _copiesCtrl.dispose();
    super.dispose();
  }

  int get _copies {
    final n = int.tryParse(_copiesCtrl.text) ?? 1;
    return n.clamp(1, 1000).toInt();
  }

  List<LabelItem> get _items => [
        LabelItem(
          name: widget.name,
          price: widget.price,
          unit: widget.unit,
          barcode: widget.barcode,
          article: widget.article,
          color: widget.color,
          size: widget.size,
          copies: _copies,
        )
      ];

  LayoutChoice get _choice => LayoutChoice(
      layout: _layout,
      showPrice: _showPrice,
      showStore: _showStore,
      design: _design);

  Future<void> _run(Future<void> Function() job) async {
    setState(() => _busy = true);
    await job();
    if (!mounted) return;
    setState(() => _busy = false);
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) =>
      GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? AppColors.primary.withOpacity(0.15) : C.bg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
                color: selected ? AppColors.primary : C.cardBorder,
                width: selected ? 1.5 : 1),
          ),
          child: Text(label,
              style: TextStyle(
                  color: selected ? AppColors.primary : C.textSub,
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400)),
        ),
      );

  Widget _title(String t) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 8),
        child: Text(t,
            style: TextStyle(
                color: C.textSub, fontSize: 11, fontWeight: FontWeight.w600)),
      );

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: C.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                const Icon(Icons.qr_code_2_rounded,
                    color: AppColors.primary, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('Print Barcode Labels',
                      style: TextStyle(
                          color: C.text,
                          fontSize: 16,
                          fontWeight: FontWeight.w800)),
                ),
                GestureDetector(
                    onTap: () => Get.back(),
                    child: Icon(Icons.close_rounded,
                        color: C.textSub, size: 20)),
              ]),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    color: C.bg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: C.cardBorder)),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.name,
                          style: TextStyle(
                              color: C.text,
                              fontSize: 13,
                              fontWeight: FontWeight.w700)),
                      const SizedBox(height: 2),
                      Text(widget.barcode,
                          style: TextStyle(
                              color: C.textSub,
                              fontSize: 12,
                              letterSpacing: 1.2,
                              fontFamily: 'monospace')),
                    ]),
              ),

              _title('NUMBER OF LABELS'),
              Row(children: [
                SizedBox(
                  width: 90,
                  child: TextField(
                    controller: _copiesCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    onChanged: (_) => setState(() {}),
                    style: TextStyle(
                        color: C.text,
                        fontSize: 15,
                        fontWeight: FontWeight.w700),
                    decoration: InputDecoration(
                      isDense: true,
                      filled: true,
                      fillColor: C.bg,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(color: C.cardBorder)),
                      enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(color: C.cardBorder)),
                      focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                              color: AppColors.primary, width: 1.5)),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final n in const [1, 5, 10, 20, 50, 100])
                      _chip('$n', _copies == n,
                          () => setState(() => _copiesCtrl.text = '$n')),
                  ]),
                ),
              ]),

              LabelDesignInfo(design: _design),

              _title('LABEL SIZE'),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final l in LabelLayout.values.where((l) => l != LabelLayout.custom))
                  _chip(l.label, _layout == l,
                      () => setState(() => _layout = l)),
              ]),
              if (_layout.isSheet)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('40 labels fit on one A4 sticker sheet.',
                      style: TextStyle(color: C.textMuted, fontSize: 11)),
                ),

              _title('SHOW ON LABEL'),
              Row(children: [
                Expanded(
                  child: CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    activeColor: AppColors.primary,
                    title: Text('Price',
                        style: TextStyle(color: C.text, fontSize: 13)),
                    value: _showPrice,
                    onChanged: (v) => setState(() => _showPrice = v ?? true),
                  ),
                ),
                Expanded(
                  child: CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    activeColor: AppColors.primary,
                    title: Text('Store name',
                        style: TextStyle(color: C.text, fontSize: 13)),
                    value: _showStore,
                    onChanged: (v) => setState(() => _showStore = v ?? true),
                  ),
                ),
              ]),

              const SizedBox(height: 18),
              Row(children: [
                Expanded(
                  child: GestureDetector(
                    onTap: _busy
                        ? null
                        : () => _run(() => LabelService.instance
                            .savePdf(items: _items, choice: _choice)),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                          color: C.bg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: C.cardBorder)),
                      child: Center(
                        child: Text('Save PDF',
                            style: TextStyle(
                                color: C.text,
                                fontSize: 13,
                                fontWeight: FontWeight.w600)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: GestureDetector(
                    onTap: _busy
                        ? null
                        : () => _run(() => LabelService.instance
                            .printLabels(items: _items, choice: _choice)),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                          color: _busy ? C.cardBorder : AppColors.primary,
                          borderRadius: BorderRadius.circular(10)),
                      child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.print_rounded,
                                color: Colors.white, size: 16),
                            const SizedBox(width: 8),
                            Text(
                                _busy
                                    ? 'Preparing…'
                                    : 'Print $_copies label${_copies == 1 ? '' : 's'}',
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700)),
                          ]),
                    ),
                  ),
                ),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}
