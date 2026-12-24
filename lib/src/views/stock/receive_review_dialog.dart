// lib/src/views/stock/receive_review_dialog.dart
//
// Last look before saving a stock receipt. Shows every size / colour variant
// after merging cartons, which ones are NEW and which already exist (and what
// their stock becomes), and lets the shopkeeper type or SCAN a manufacturer
// barcode for new variants. Variants left blank get an in-store barcode.
//
// Returns: variant key → manufacturer barcode (only the ones typed), or
// null when cancelled.

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:posora/src/controllers/pos_controller.dart';
import 'package:posora/src/controllers/product_controller.dart';
import 'package:posora/src/models/receiving_models.dart';
import 'package:posora/src/theme/ai_app_theme.dart';
import 'package:posora/src/utils/scanner_services.dart';
import 'package:posora/src/views/stock/stock_ui.dart';

Future<Map<String, String>?> showReceiveReviewDialog({
  required List<VariantPlan> plans,
  required int totalCartons,
  required int totalPairs,
  required double totalAmount,
  required String supplierName,
}) =>
    Get.dialog<Map<String, String>>(
      _ReviewDialog(
        plans: plans,
        totalCartons: totalCartons,
        totalPairs: totalPairs,
        totalAmount: totalAmount,
        supplierName: supplierName,
      ),
      barrierDismissible: false,
    );

class _ReviewDialog extends StatefulWidget {
  final List<VariantPlan> plans;
  final int totalCartons;
  final int totalPairs;
  final double totalAmount;
  final String supplierName;
  const _ReviewDialog({
    required this.plans,
    required this.totalCartons,
    required this.totalPairs,
    required this.totalAmount,
    required this.supplierName,
  });

  @override
  State<_ReviewDialog> createState() => _ReviewDialogState();
}

class _ReviewDialogState extends State<_ReviewDialog> {
  final Map<String, TextEditingController> _ctrls = {};
  late final Set<String> _storeBarcodes;

  @override
  void initState() {
    super.initState();
    _storeBarcodes = Get.find<ProductsController>()
        .products
        .where((p) => p.barcode.isNotEmpty)
        .map((p) => p.barcode)
        .toSet();
    for (final p in widget.plans) {
      if (p.isNew || p.existingBarcode.isEmpty) {
        _ctrls[p.key] = TextEditingController();
      }
    }
  }

  @override
  void dispose() {
    for (final c in _ctrls.values) {
      c.dispose();
    }
    _restorePosScanner();
    super.dispose();
  }

  static void _restorePosScanner() {
    try {
      ScannerService.to.setListener(Get.find<PosController>().onScanResult);
    } catch (_) {
      try {
        ScannerService.to.setListener(null);
      } catch (_) {}
    }
  }

  int get _newCount => widget.plans.where((p) => p.isNew).length;
  int get _existingCount => widget.plans.length - _newCount;
  int get _typedCount =>
      _ctrls.values.where((c) => c.text.trim().isNotEmpty).length;

  /// key → problem text, for barcodes that clash with a product or another row.
  Map<String, String> get _problems {
    final out = <String, String>{};
    final seen = <String, String>{};
    for (final e in _ctrls.entries) {
      final code = e.value.text.trim();
      if (code.isEmpty) continue;
      if (_storeBarcodes.contains(code)) {
        out[e.key] = 'Already used by another product';
      } else if (seen.containsKey(code)) {
        out[e.key] = 'Typed twice in this list';
        out[seen[code]!] = 'Typed twice in this list';
      } else {
        seen[code] = e.key;
      }
    }
    return out;
  }

  void _confirm() {
    if (_problems.isNotEmpty) return;
    final out = <String, String>{};
    _ctrls.forEach((k, c) {
      final t = c.text.trim();
      if (t.isNotEmpty) out[k] = t;
    });
    Get.back(result: out);
  }

  Widget _head(String t, {int flex = 1, double? width}) {
    final w = Text(t,
        style: TextStyle(
            color: C.textMuted, fontSize: 11, fontWeight: FontWeight.w600));
    return width != null
        ? SizedBox(width: width, child: w)
        : Expanded(flex: flex, child: w);
  }

  Widget _stat(String label, String value, {Color? color}) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
              color: C.bg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: C.cardBorder)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: TextStyle(color: C.textMuted, fontSize: 10)),
            const SizedBox(height: 2),
            Text(value,
                style: TextStyle(
                    color: color ?? C.text,
                    fontSize: 15,
                    fontWeight: FontWeight.w800)),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final problems = _problems;
    final canSave = problems.isEmpty;

    return Dialog(
      backgroundColor: C.card,
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints:
            BoxConstraints(maxWidth: 1040, maxHeight: size.height * 0.92),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              const Icon(Icons.fact_check_rounded,
                  color: AppColors.primary, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Review before saving',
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
            Row(children: [
              _stat('Cartons', '${widget.totalCartons}'),
              const SizedBox(width: 8),
              _stat('Variants', '${widget.plans.length}'),
              const SizedBox(width: 8),
              _stat('New products', '$_newCount', color: AppColors.green),
              const SizedBox(width: 8),
              _stat('Existing (stock added)', '$_existingCount',
                  color: AppColors.orange),
              const SizedBox(width: 8),
              _stat('Pairs', '${widget.totalPairs}'),
              const SizedBox(width: 8),
              _stat('Purchase total', fmtMoney(widget.totalAmount),
                  color: AppColors.primary),
            ]),
            const SizedBox(height: 10),
            if (_ctrls.isNotEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                    'Have a manufacturer barcode? Click a Barcode box and scan '
                    'or type it. Leave it empty and Posora makes one.',
                    style: TextStyle(color: C.textMuted, fontSize: 11)),
              ),
            const SizedBox(height: 8),

            // ── Table ───────────────────────────────────────────────────
            Flexible(
              child: Container(
                decoration: BoxDecoration(
                    color: C.bg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: C.cardBorder)),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                    child: Row(children: [
                      _head('Article', flex: 3),
                      _head('Colour', flex: 2),
                      _head('Size', width: 46),
                      _head('Qty', width: 44),
                      _head('Status', flex: 4),
                      _head('SKU', flex: 3),
                      _head('Barcode', flex: 4),
                    ]),
                  ),
                  Divider(height: 1, color: C.cardBorder),
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: widget.plans.length,
                      separatorBuilder: (_, __) =>
                          Divider(height: 1, color: C.cardBorder),
                      itemBuilder: (_, i) => _row(widget.plans[i], problems),
                    ),
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 12),

            // ── Footer ──────────────────────────────────────────────────
            Row(children: [
              Expanded(
                child: Text(
                    problems.isNotEmpty
                        ? '⚠️ Fix the barcodes marked in red to continue.'
                        : (widget.supplierName.isNotEmpty
                            ? 'Supplier: ${widget.supplierName}'
                            : ''),
                    style: TextStyle(
                        color: problems.isNotEmpty ? AppColors.red : C.textSub,
                        fontSize: 12)),
              ),
              sButton('Back to edit', () => Get.back()),
              const SizedBox(width: 10),
              sButton('Confirm & Save', canSave ? _confirm : null,
                  icon: Icons.check_circle_rounded, primary: true),
            ]),
          ]),
        ),
      ),
    );
  }

  Widget _row(VariantPlan p, Map<String, String> problems) {
    final String status;
    final Color statusColor;
    if (p.isNew) {
      status = 'NEW product';
      statusColor = AppColors.green;
    } else {
      final after = p.existingStock + p.qty;
      status = 'Exists · stock ${_n(p.existingStock)} → ${_n(after)}'
          '${p.priceChanges ? '\nPrice ${_n(p.existingPrice)} → ${_n(p.price)}' : ''}';
      statusColor = AppColors.orange;
    }
    final ctrl = _ctrls[p.key];
    final problem = problems[p.key];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Expanded(
            flex: 3,
            child: Text(p.articleNo,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: C.text, fontSize: 12))),
        Expanded(
            flex: 2,
            child: Text(p.color,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: C.textSub, fontSize: 12))),
        SizedBox(
            width: 46,
            child: Text(p.size,
                style: TextStyle(
                    color: C.text,
                    fontSize: 12,
                    fontWeight: FontWeight.w700))),
        SizedBox(
            width: 44,
            child: Text('${p.qty}',
                style: TextStyle(
                    color: C.text,
                    fontSize: 12,
                    fontWeight: FontWeight.w700))),
        Expanded(
            flex: 4,
            child: Text(status,
                style: TextStyle(
                    color: statusColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w600))),
        Expanded(
            flex: 3,
            child: Text(p.sku,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: C.textSub,
                    fontSize: 11,
                    fontFamily: 'monospace'))),
        Expanded(
          flex: 4,
          child: ctrl == null
              ? Text(p.existingBarcode,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: C.textMuted,
                      fontSize: 11,
                      fontFamily: 'monospace'))
              : _BarcodeCell(
                  controller: ctrl,
                  error: problem,
                  onChanged: () => setState(() {}),
                ),
        ),
      ]),
    );
  }

  static String _n(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);
}

/// Barcode box. While it has focus, a barcode scanner fills it (the scanner
/// would otherwise send the code to the POS).
class _BarcodeCell extends StatefulWidget {
  final TextEditingController controller;
  final String? error;
  final VoidCallback onChanged;
  const _BarcodeCell(
      {required this.controller, this.error, required this.onChanged});

  @override
  State<_BarcodeCell> createState() => _BarcodeCellState();
}

class _BarcodeCellState extends State<_BarcodeCell> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (_focus.hasFocus) {
        try {
          ScannerService.to.setListener((code) {
            widget.controller.text = code;
            widget.onChanged();
            _focus.nextFocus(); // ready for the next row
          });
        } catch (_) {}
      } else {
        _ReviewDialogState._restorePosScanner();
      }
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: widget.controller,
      focusNode: _focus,
      onChanged: (_) => widget.onChanged(),
      onSubmitted: (_) => _focus.nextFocus(),
      style: TextStyle(color: C.text, fontSize: 11, fontFamily: 'monospace'),
      decoration: sDeco(hint: 'Auto', dense: true).copyWith(
        errorText: widget.error,
        errorStyle: const TextStyle(fontSize: 9, height: 1),
        enabledBorder: widget.error != null
            ? OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: AppColors.red))
            : null,
      ),
    );
  }
}
