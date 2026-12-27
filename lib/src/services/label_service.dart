// lib/src/services/label_service.dart
//
// Builds barcode label PDFs and sends them to the printer.
//
//   • Roll labels  — one label per page (thermal / sticker label printers):
//                    50×30 mm or 40×30 mm
//   • A4 sheet     — 4 × 10 labels (48×27 mm) on a normal A4 sticker sheet
//
// One barcode can be printed many times: each LabelItem has a [copies]
// count.

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:barcode/barcode.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/material.dart' show Color;
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'package:posora/src/controllers/settings_controller.dart';
import 'package:posora/src/utils/barcode_utils.dart';

enum LabelLayout {
  roll50x30('Roll 50 × 30 mm', 50, 30, false),
  roll40x30('Roll 40 × 30 mm', 40, 30, false),
  a4Sheet('A4 sheet (4 × 10)', 48, 27, true),
  custom('Custom size', 50, 30, false);

  final String label;
  final double widthMm;
  final double heightMm;
  final bool isSheet;
  const LabelLayout(this.label, this.widthMm, this.heightMm, this.isSheet);
}

/// The real size used to draw one label (a preset, or the custom size).
class LabelSpec {
  final double widthMm;
  final double heightMm;
  final bool isSheet;
  const LabelSpec(this.widthMm, this.heightMm, this.isSheet);
}

class LabelItem {
  final String name;
  final double price;
  final String unit;
  final String barcode;
  final int copies;
  final String article;
  final String color;
  final String size;
  const LabelItem({
    required this.name,
    required this.price,
    required this.unit,
    required this.barcode,
    this.copies = 1,
    this.article = '',
    this.color = '',
    this.size = '',
  });

  bool get isVariant => article.isNotEmpty || color.isNotEmpty || size.isNotEmpty;
}

class LabelService {
  LabelService._();
  static final LabelService instance = LabelService._();

  static const double _mm = PdfPageFormat.mm;

  pw.Font? _regular;
  pw.Font? _bold;

  Future<void> _loadFonts() async {
    if (_regular != null) return;
    try {
      final reg = await rootBundle.load('assets/fonts/NotoSans-Regular.ttf');
      final bold = await rootBundle.load('assets/fonts/NotoSans-Bold.ttf');
      _regular = pw.Font.ttf(reg);
      _bold = pw.Font.ttf(bold);
    } catch (_) {
      _regular = null;
      _bold = null;
    }
  }

  /// Shoe / clothes store → every label uses the shoe-box sticker layout,
  /// even for an older product that has no article / colour / size yet.
  bool get _isVariantStore {
    try {
      return Get.find<SettingsController>().profile.variants;
    } catch (_) {
      return false;
    }
  }

  String get _storeName {
    try {
      return Get.find<SettingsController>().businessName.value;
    } catch (_) {
      return '';
    }
  }

  pw.Widget _label(
    LabelItem it,
    LabelSpec layout, {
    required bool showPrice,
    required bool showStore,
  }) {
    final isEan = BarcodeUtils.isValidEan13(it.barcode);
    final bc = isEan ? Barcode.ean13() : Barcode.code128();
    final priceText = 'Rs ${it.price.toStringAsFixed(0)}'
        '${it.unit != 'pcs' ? ' / ${it.unit}' : ''}';

    // ── Shoe / clothes label (like a printed shoe-box sticker) ──────────
    //        STORE NAME            (bold, fills the width)
    //     |||||||||||||||||        (small, wide barcode — no digits under it)
    //   ARTICLE-CODE      COLOUR   (colour bold)
    //   RS 2799               5    (price bold, size big)
    // Everything scales with the label size (50 x 30 mm is the base).
    if (it.isVariant || _isVariantStore) {
      final s = math
          .min(layout.widthMm / 50, layout.heightMm / 30)
          .clamp(0.5, 3.0)
          .toDouble();
      final articleText = it.article.isNotEmpty ? it.article : it.name;
      final storeLine = showStore && _storeName.isNotEmpty;
      return pw.Container(
        width: layout.widthMm * _mm,
        height: layout.heightMm * _mm,
        padding: pw.EdgeInsets.symmetric(
            horizontal: 2.2 * s * _mm, vertical: 1.4 * s * _mm),
        decoration: layout.isSheet
            ? pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.grey300, width: 0.3))
            : null,
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          mainAxisAlignment: pw.MainAxisAlignment.spaceEvenly,
          children: [
            if (storeLine)
              pw.FittedBox(
                fit: pw.BoxFit.scaleDown,
                child: pw.Text(_storeName.toUpperCase(),
                    maxLines: 1,
                    style: pw.TextStyle(
                        fontSize: 9.5 * s, fontWeight: pw.FontWeight.bold)),
              ),
            pw.Padding(
              padding: pw.EdgeInsets.symmetric(horizontal: 2.5 * s * _mm),
              child: pw.SizedBox(
                height: 6.5 * s * _mm,
                child: pw.BarcodeWidget(
                  barcode: bc,
                  data: it.barcode,
                  drawText: false,
                ),
              ),
            ),
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Expanded(
                  child: pw.Text(articleText,
                      maxLines: 1,
                      style: pw.TextStyle(fontSize: 7.5 * s)),
                ),
                if (it.color.isNotEmpty)
                  pw.Padding(
                    padding: pw.EdgeInsets.only(left: 1.5 * s * _mm),
                    child: pw.Text(it.color.toUpperCase(),
                        maxLines: 1,
                        style: pw.TextStyle(
                            fontSize: 10.5 * s,
                            fontWeight: pw.FontWeight.bold)),
                  ),
              ],
            ),
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Expanded(
                  child: showPrice
                      ? pw.Text('RS ${it.price.toStringAsFixed(0)}',
                          maxLines: 1,
                          style: pw.TextStyle(
                              fontSize: 10.5 * s,
                              fontWeight: pw.FontWeight.bold))
                      : pw.SizedBox(),
                ),
                if (it.size.isNotEmpty)
                  pw.ConstrainedBox(
                    constraints: pw.BoxConstraints(
                        maxWidth: layout.widthMm * 0.3 * _mm),
                    child: pw.FittedBox(
                      fit: pw.BoxFit.scaleDown,
                      child: pw.Text(it.size,
                          maxLines: 1,
                          style: pw.TextStyle(
                              fontSize: 17 * s,
                              fontWeight: pw.FontWeight.bold)),
                    ),
                  ),
              ],
            ),
          ],
        ),
      );
    }

    return pw.Container(
      width: layout.widthMm * _mm,
      height: layout.heightMm * _mm,
      padding: pw.EdgeInsets.symmetric(horizontal: 2 * _mm, vertical: 1.2 * _mm),
      decoration: layout.isSheet
          ? pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey300, width: 0.3))
          : null,
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          if (showStore && _storeName.isNotEmpty)
            pw.Text(_storeName,
                maxLines: 1,
                style: const pw.TextStyle(fontSize: 6, color: PdfColors.grey700)),
          pw.Text(it.name,
              maxLines: 1,
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                  fontSize: 8,
                  fontWeight: pw.FontWeight.bold)),
          if (showPrice)
            pw.Text(priceText,
                maxLines: 1,
                style: pw.TextStyle(
                    fontSize: 9, fontWeight: pw.FontWeight.bold)),
          pw.Expanded(
            child: pw.Padding(
              padding: pw.EdgeInsets.only(top: 0.8 * _mm),
              child: pw.BarcodeWidget(
                barcode: bc,
                data: it.barcode,
                drawText: true,
                textStyle: const pw.TextStyle(fontSize: 7),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<pw.Document> build({
    required List<LabelItem> items,
    required LabelLayout layout,
    bool showPrice = true,
    bool showStore = true,
    double? customWidthMm,
    double? customHeightMm,
  }) async {
    await _loadFonts();
    final spec = layout == LabelLayout.custom
        ? LabelSpec((customWidthMm ?? 50).clamp(20, 200).toDouble(),
            (customHeightMm ?? 30).clamp(15, 200).toDouble(), false)
        : LabelSpec(layout.widthMm, layout.heightMm, layout.isSheet);
    final doc = (_regular != null && _bold != null)
        ? pw.Document(
            theme: pw.ThemeData.withFont(base: _regular!, bold: _bold!))
        : pw.Document();

    // Expand copies
    final labels = <LabelItem>[
      for (final it in items)
        for (var i = 0; i < it.copies; i++) it,
    ];

    if (spec.isSheet) {
      doc.addPage(pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: pw.EdgeInsets.all(5 * _mm),
        build: (_) => [
          pw.Wrap(children: [
            for (final it in labels)
              _label(it, spec, showPrice: showPrice, showStore: showStore),
          ]),
        ],
      ));
    } else {
      final fmt = PdfPageFormat(
          spec.widthMm * _mm, spec.heightMm * _mm,
          marginAll: 0);
      for (final it in labels) {
        doc.addPage(pw.Page(
          pageFormat: fmt,
          margin: pw.EdgeInsets.zero,
          build: (_) =>
              _label(it, spec, showPrice: showPrice, showStore: showStore),
        ));
      }
    }
    return doc;
  }

  /// PDF bytes for the in-app preview.
  Future<Uint8List> buildBytes({
    required List<LabelItem> items,
    required LayoutChoice choice,
  }) async {
    final doc = await build(
      items: items,
      layout: choice.layout,
      showPrice: choice.showPrice,
      showStore: choice.showStore,
      customWidthMm: choice.customWidthMm,
      customHeightMm: choice.customHeightMm,
    );
    return doc.save();
  }

  // ── Print ────────────────────────────────────────────────────────────────

  Future<void> printLabels({
    required List<LabelItem> items,
    required LayoutChoice choice,
  }) async {
    try {
      final doc = await build(
        items: items,
        layout: choice.layout,
        showPrice: choice.showPrice,
        showStore: choice.showStore,
        customWidthMm: choice.customWidthMm,
        customHeightMm: choice.customHeightMm,
      );
      final bytes = await doc.save();

      final printers = await Printing.listPrinters();
      if (printers.isEmpty) {
        _info('🖨️ No Printer Found',
            'No printer is connected.\nConnect one, or use "Save PDF".');
        return;
      }
      await Future.delayed(const Duration(milliseconds: 150));
      await Printing.layoutPdf(
        onLayout: (_) async => bytes,
        name: 'Barcode-Labels',
      );
    } catch (e, st) {
      debugPrint('❌ label print failed: $e\n$st');
      _err('Label print failed', e.toString());
    }
  }

  Future<void> savePdf({
    required List<LabelItem> items,
    required LayoutChoice choice,
  }) async {
    try {
      final doc = await build(
        items: items,
        layout: choice.layout,
        showPrice: choice.showPrice,
        showStore: choice.showStore,
        customWidthMm: choice.customWidthMm,
        customHeightMm: choice.customHeightMm,
      );
      final bytes = await doc.save();
      if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
        final dir = await getApplicationDocumentsDirectory();
        final stamp = DateTime.now().millisecondsSinceEpoch;
        final file = File('${dir.path}/Barcode-Labels-$stamp.pdf');
        await file.writeAsBytes(bytes);
        // Open it right away in the default PDF viewer (Preview on Mac,
        // Edge / Adobe on Windows).
        try {
          if (Platform.isMacOS) {
            await Process.run('open', [file.path]);
          } else if (Platform.isWindows) {
            await Process.run('cmd', ['/c', 'start', '', file.path]);
          } else {
            await Process.run('xdg-open', [file.path]);
          }
        } catch (e) {
          debugPrint('open pdf failed: $e');
        }
        Get.snackbar('💾 PDF Saved', file.path,
            backgroundColor: const Color(0xFF0D2E1F),
            colorText: const Color(0xFF00C896),
            duration: const Duration(seconds: 4));
      } else {
        await Printing.sharePdf(bytes: bytes, filename: 'Barcode-Labels.pdf');
      }
    } catch (e) {
      _err('Save failed', e.toString());
    }
  }

  void _info(String t, String m) => Get.snackbar(t, m,
      backgroundColor: const Color(0xFF1C2333),
      colorText: const Color(0xFFE8EAF0),
      duration: const Duration(seconds: 4));

  void _err(String t, String m) => Get.snackbar('❌ $t', m,
      backgroundColor: const Color(0xFF2A1A1A),
      colorText: const Color(0xFFFF4D6A),
      duration: const Duration(seconds: 4));
}

/// What the user chose in the Print Labels dialog.
class LayoutChoice {
  final LabelLayout layout;
  final bool showPrice;
  final bool showStore;
  final double? customWidthMm;
  final double? customHeightMm;
  const LayoutChoice({
    required this.layout,
    this.showPrice = true,
    this.showStore = true,
    this.customWidthMm,
    this.customHeightMm,
  });
}
