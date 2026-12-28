// lib/src/views/stock/label_batch_dialog.dart
//
// Print barcode labels for MANY variants at once:
//   • one label per pair received (copies pre-filled, editable per row)
//   • tick "all" or only the variants you want
//   • print preview inside the app
//   • thermal roll sizes, A4 sticker sheet or a custom size
//   • Save PDF / Print
//
// Barcodes are never created here — they come from the saved products, so
// reprinting always gives the same barcode.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:printing/printing.dart';

import 'package:posora/src/models/receiving_models.dart';
import 'package:posora/src/services/label_service.dart';
import 'package:posora/src/views/stock/label_design_picker.dart';
import 'package:posora/src/theme/ai_app_theme.dart';
import 'package:posora/src/views/stock/stock_ui.dart';

Future<void> showLabelBatchDialog({
  required String title,
  required List<ReceivedVariant> variants,
}) =>
    Get.dialog(
      _LabelBatchDialog(title: title, variants: variants),
      barrierDismissible: false,
    );

class _LabelBatchDialog extends StatefulWidget {
  final String title;
  final List<ReceivedVariant> variants;
  const _LabelBatchDialog({required this.title, required this.variants});

  @override
  State<_LabelBatchDialog> createState() => _LabelBatchDialogState();
}

class _LabelBatchDialogState extends State<_LabelBatchDialog> {
  late final List<bool> _selected;
  late final List<int> _copies;
  late final List<TextEditingController> _copyCtrls;

  LabelLayout _layout = LabelService.instance.defaultLayout;
  final LabelDesign _design = LabelService.instance.currentDesign;
  bool _showPrice = LabelService.instance.defaultShowPrice;
  bool _showStore = LabelService.instance.defaultShowStore;
  final _wCtrl = TextEditingController(text: '50');
  final _hCtrl = TextEditingController(text: '30');
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final n = widget.variants.length;
    _selected = List<bool>.filled(n, true);
    // One label per physical pair received.
    _copies = [for (final v in widget.variants) v.qty.clamp(1, 1000).toInt()];
    _copyCtrls = [for (final c in _copies) TextEditingController(text: '$c')];
  }

  @override
  void dispose() {
    for (final c in _copyCtrls) {
      c.dispose();
    }
    _wCtrl.dispose();
    _hCtrl.dispose();
    super.dispose();
  }

  bool get _allSelected => _selected.every((e) => e);

  int get _labelCount {
    var t = 0;
    for (var i = 0; i < _selected.length; i++) {
      if (_selected[i]) t += _copies[i];
    }
    return t;
  }

  int get _variantCount => _selected.where((e) => e).length;

  List<LabelItem> _items({int? maxLabels}) {
    final out = <LabelItem>[];
    var left = maxLabels;
    for (var i = 0; i < widget.variants.length; i++) {
      if (!_selected[i]) continue;
      var copies = _copies[i];
      if (left != null) {
        if (left <= 0) break;
        if (copies > left) copies = left;
        left -= copies;
      }
      final p = widget.variants[i].product;
      out.add(LabelItem(
        name: p.name,
        price: p.price,
        unit: p.unit,
        barcode: p.barcode,
        article: p.article,
        color: p.color,
        size: p.size,
        copies: copies,
      ));
    }
    return out;
  }

  LayoutChoice get _choice => LayoutChoice(
        layout: _layout,
        showPrice: _showPrice,
        showStore: _showStore,
        customWidthMm: double.tryParse(_wCtrl.text),
        customHeightMm: double.tryParse(_hCtrl.text),
        design: _design,
      );

  Future<void> _run(Future<void> Function() job) async {
    if (_labelCount == 0) {
      Get.snackbar('Nothing selected', 'Tick at least one variant',
          backgroundColor: C.card, colorText: AppColors.red);
      return;
    }
    setState(() => _busy = true);
    try {
      await job();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _preview() async {
    if (_labelCount == 0) {
      Get.snackbar('Nothing selected', 'Tick at least one variant',
          backgroundColor: C.card, colorText: AppColors.red);
      return;
    }
    setState(() => _busy = true);
    try {
      // Preview only the first 24 labels so a big receipt opens instantly.
      const cap = 24;
      final bytes = await LabelService.instance
          .buildBytes(items: _items(maxLabels: cap), choice: _choice);
      if (!mounted) return;
      await Get.dialog(Dialog(
        backgroundColor: C.card,
        insetPadding: const EdgeInsets.all(24),
        child: SizedBox(
          width: 720,
          height: 620,
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 12, 8),
              child: Row(children: [
                Expanded(
                  child: Text(
                      _labelCount > cap
                          ? 'Preview — first $cap of $_labelCount labels'
                          : 'Preview — $_labelCount label${_labelCount == 1 ? '' : 's'}',
                      style: TextStyle(
                          color: C.text,
                          fontSize: 15,
                          fontWeight: FontWeight.w700)),
                ),
                IconButton(
                    onPressed: () => Get.back(),
                    icon: Icon(Icons.close_rounded, color: C.textSub)),
              ]),
            ),
            Expanded(
              child: PdfPreview(
                build: (_) async => bytes,
                canChangePageFormat: false,
                canChangeOrientation: false,
                canDebug: false,
                allowSharing: false,
                allowPrinting: false,
                useActions: false,
                maxPageWidth: 520,
                pdfPreviewPageDecoration: const BoxDecoration(
                  color: Colors.white,
                ),
              ),
            ),
          ]),
        ),
      ));
    } catch (e) {
      Get.snackbar('Preview failed', e.toString(),
          backgroundColor: C.card, colorText: AppColors.red);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _head(String t, {int flex = 1, double? width}) {
    final w = Text(t,
        style: TextStyle(
            color: C.textMuted, fontSize: 11, fontWeight: FontWeight.w600));
    return width != null
        ? SizedBox(width: width, child: w)
        : Expanded(flex: flex, child: w);
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    return Dialog(
      backgroundColor: C.card,
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
            maxWidth: 860, maxHeight: size.height * 0.92),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              const Icon(Icons.qr_code_2_rounded,
                  color: AppColors.primary, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(widget.title,
                    style: TextStyle(
                        color: C.text,
                        fontSize: 16,
                        fontWeight: FontWeight.w800)),
              ),
              GestureDetector(
                  onTap: () => Get.back(),
                  child: Icon(Icons.close_rounded, color: C.textSub)),
            ]),
            const SizedBox(height: 12),

            // ── Variants table ──────────────────────────────────────────
            Container(
              decoration: BoxDecoration(
                  color: C.bg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: C.cardBorder)),
              constraints: BoxConstraints(maxHeight: size.height * 0.34),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
                  child: Row(children: [
                    SizedBox(
                      width: 40,
                      child: Checkbox(
                        value: _allSelected,
                        activeColor: AppColors.primary,
                        onChanged: (v) => setState(() {
                          for (var i = 0; i < _selected.length; i++) {
                            _selected[i] = v ?? false;
                          }
                        }),
                      ),
                    ),
                    _head('Article', flex: 3),
                    _head('Colour', flex: 2),
                    _head('Size', width: 54),
                    _head('Barcode', flex: 3),
                    _head('Pairs', width: 50),
                    _head('Labels', width: 70),
                  ]),
                ),
                Divider(height: 1, color: C.cardBorder),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: widget.variants.length,
                    separatorBuilder: (_, __) =>
                        Divider(height: 1, color: C.cardBorder),
                    itemBuilder: (_, i) {
                      final v = widget.variants[i];
                      final p = v.product;
                      return Padding(
                        padding: const EdgeInsets.fromLTRB(8, 2, 12, 2),
                        child: Row(children: [
                          SizedBox(
                            width: 40,
                            child: Checkbox(
                              value: _selected[i],
                              activeColor: AppColors.primary,
                              onChanged: (x) =>
                                  setState(() => _selected[i] = x ?? false),
                            ),
                          ),
                          Expanded(
                              flex: 3,
                              child: Text(
                                  p.article.isNotEmpty ? p.article : p.name,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      color: C.text, fontSize: 12))),
                          Expanded(
                              flex: 2,
                              child: Text(p.color,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      color: C.textSub, fontSize: 12))),
                          SizedBox(
                              width: 54,
                              child: Text(p.size,
                                  style: TextStyle(
                                      color: C.text,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700))),
                          Expanded(
                              flex: 3,
                              child: Text(p.barcode,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      color: C.textSub,
                                      fontSize: 11,
                                      fontFamily: 'monospace'))),
                          SizedBox(
                              width: 50,
                              child: Text('${v.qty}',
                                  style: TextStyle(
                                      color: C.textSub, fontSize: 12))),
                          SizedBox(
                            width: 70,
                            child: TextField(
                              controller: _copyCtrls[i],
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly
                              ],
                              onChanged: (t) => setState(() => _copies[i] =
                                  (int.tryParse(t) ?? 1)
                                      .clamp(1, 1000)
                                      .toInt()),
                              style: TextStyle(
                                  color: C.text,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700),
                              decoration: sDeco(dense: true),
                            ),
                          ),
                        ]),
                      );
                    },
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 14),

            // ── Options ────────────────────────────────────────────────
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LabelDesignInfo(design: _design),
                      const SizedBox(height: 14),
                      sLabel('LABEL SIZE'),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final l in LabelLayout.values)
                          sChip(l.label, _layout == l,
                              () => setState(() => _layout = l)),
                      ]),
                      if (_layout == LabelLayout.custom)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Row(children: [
                            SizedBox(
                              width: 90,
                              child: TextField(
                                controller: _wCtrl,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                        decimal: true),
                                onChanged: (_) => setState(() {}),
                                style: TextStyle(color: C.text, fontSize: 13),
                                decoration: sDeco(hint: 'Width'),
                              ),
                            ),
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                              child: Text('×',
                                  style: TextStyle(color: C.textSub)),
                            ),
                            SizedBox(
                              width: 90,
                              child: TextField(
                                controller: _hCtrl,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                        decimal: true),
                                onChanged: (_) => setState(() {}),
                                style: TextStyle(color: C.text, fontSize: 13),
                                decoration: sDeco(hint: 'Height'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text('mm  (match your label roll)',
                                style: TextStyle(
                                    color: C.textMuted, fontSize: 11)),
                          ]),
                        ),
                      if (_layout.isSheet)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text('40 labels fit on one A4 sticker sheet.',
                              style: TextStyle(
                                  color: C.textMuted, fontSize: 11)),
                        ),
                      const SizedBox(height: 8),
                      Row(children: [
                        Checkbox(
                            value: _showPrice,
                            activeColor: AppColors.primary,
                            onChanged: (v) =>
                                setState(() => _showPrice = v ?? true)),
                        Text('Price',
                            style: TextStyle(color: C.text, fontSize: 13)),
                        const SizedBox(width: 18),
                        Checkbox(
                            value: _showStore,
                            activeColor: AppColors.primary,
                            onChanged: (v) =>
                                setState(() => _showStore = v ?? true)),
                        Text('Store name',
                            style: TextStyle(color: C.text, fontSize: 13)),
                      ]),
                    ]),
              ),
            ),
            const SizedBox(height: 10),

            // ── Actions ────────────────────────────────────────────────
            Row(children: [
              Expanded(
                child: Text(
                    '$_labelCount label${_labelCount == 1 ? '' : 's'} '
                    'from $_variantCount variant${_variantCount == 1 ? '' : 's'}',
                    style: TextStyle(
                        color: C.textSub,
                        fontSize: 12,
                        fontWeight: FontWeight.w600)),
              ),
              sButton('Preview', _busy ? null : _preview,
                  icon: Icons.visibility_rounded),
              const SizedBox(width: 8),
              sButton(
                  'Save PDF',
                  _busy
                      ? null
                      : () => _run(() => LabelService.instance
                          .savePdf(items: _items(), choice: _choice)),
                  icon: Icons.picture_as_pdf_rounded),
              const SizedBox(width: 8),
              sButton(
                  'Print',
                  _busy
                      ? null
                      : () => _run(() => LabelService.instance
                          .printLabels(items: _items(), choice: _choice)),
                  icon: Icons.print_rounded,
                  primary: true,
                  busy: _busy),
            ]),
          ]),
        ),
      ),
    );
  }
}
