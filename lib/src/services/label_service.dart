// lib/src/services/label_service.dart
//
// Builds barcode label PDFs and sends them to the printer.
//
//   • Roll labels  — one label per page (thermal / sticker label printers):
//                    50×30, 40×30, 60×40 or 75×50 mm
//   • A4 sheet     — 4 × 10 labels (48×27 mm) on a normal A4 sticker sheet
//
// One barcode can be printed many times: each LabelItem has a [copies]
// count.

import 'dart:convert';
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
import 'package:sqflite/sqflite.dart' show ConflictAlgorithm;

import 'package:posora/db/database_helper.dart';
import 'package:posora/src/controllers/settings_controller.dart';
import 'package:posora/src/utils/barcode_utils.dart';
import 'package:posora/src/utils/code128.dart';

enum LabelLayout {
  roll50x30('Roll 50 × 30 mm', 50, 30, false),
  roll40x30('Roll 40 × 30 mm', 40, 30, false),
  roll60x40('Roll 60 × 40 mm', 60, 40, false),
  roll75x50('Roll 75 × 50 mm', 75, 50, false),
  a4Sheet('A4 sheet (4 × 10)', 48, 27, true),
  custom('Custom size', 50, 30, false);

  final String label;
  final double widthMm;
  final double heightMm;
  final bool isSheet;
  const LabelLayout(this.label, this.widthMm, this.heightMm, this.isSheet);
}

/// The label designs the user can pick from when printing.
enum LabelDesign {
  scanSafe('Scan-safe', 'Big barcode and big text, easy to scan (recommended)'),
  simple('Simple', 'Name, price and barcode'),
  standard('Standard', 'Barcode with number, article, colour, price, size'),
  sticker('Shoe-box sticker', 'Store name, short barcode, big size'),
  bigArticle('Big article', 'Article number in big letters'),
  priceFirst('Price first', 'Big price with the size beside it'),
  sizeBadge('Size badge', 'Size in a black box'),
  minimal('Minimal', 'Article, barcode and price only'),
  lines('Lines', 'Rows separated by thin lines'),
  boxed('Boxed', 'Border with a black header band'),
  priceTag('Price tag', 'Price in a black tag, size in a box'),
  colourBand('Colour band', 'Black band with colour and size'),
  compact('Compact', 'For small labels: three tight rows'),
  centered('Centered', 'Everything centered in a stack');

  final String label;
  final String hint;
  const LabelDesign(this.label, this.hint);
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

  /// A made-up shoe for the design gallery.
  factory LabelItem.sample() => const LabelItem(
      name: 'Sample Shoe',
      price: 2799,
      unit: 'pcs',
      barcode: '28703882-GY-42',
      article: 'A-501',
      color: 'Grey',
      size: '42');

  /// The same item, one copy (for the design previews).
  LabelItem single() => LabelItem(
      name: name,
      price: price,
      unit: unit,
      barcode: barcode,
      copies: 1,
      article: article,
      color: color,
      size: size);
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

  // ── Label designs ────────────────────────────────────────────────────────

  /// Design used when the user has not picked one yet.
  LabelDesign get defaultDesign =>
      _isVariantStore ? LabelDesign.scanSafe : LabelDesign.simple;

  LabelDesign? _picked;

  /// The design the print dialogs start with (last choice, or the default).
  LabelDesign get currentDesign => _picked ?? defaultDesign;

  static const _designKey = 'label_design';

  Future<void> loadDesign() async {
    await _loadDefaults();
    try {
      final db = await DatabaseHelper.instance.database;
      final rows = await db.query('app_kv',
          columns: ['value'], where: 'key = ?', whereArgs: [_designKey], limit: 1);
      if (rows.isEmpty) return;
      final name = (rows.first['value'] as String?) ?? '';
      for (final d in LabelDesign.values) {
        if (d.name == name) _picked = d;
      }
    } catch (e) {
      debugPrint('[labels] load design failed: $e');
    }
  }

  Future<void> setDesign(LabelDesign d) async {
    _picked = d;
    try {
      final db = await DatabaseHelper.instance.database;
      await db.insert('app_kv', {'key': _designKey, 'value': d.name},
          conflictAlgorithm: ConflictAlgorithm.replace);
    } catch (e) {
      debugPrint('[labels] save design failed: $e');
    }
  }

  // ── Defaults chosen in Settings → Barcodes & Labels ──────────────────────

  LabelLayout defaultLayout = LabelLayout.roll50x30;
  bool defaultShowPrice = true;
  bool defaultShowStore = true;

  /// Dots per inch of the label printer (most are 203; some are 300). The
  /// barcode bars are drawn as a whole number of printer dots so they print
  /// sharp and scan well.
  int printerDpi = 203;
  static const _defaultsKey = 'label_defaults';

  Future<void> _loadDefaults() async {
    try {
      final db = await DatabaseHelper.instance.database;
      final rows = await db.query('app_kv',
          columns: ['value'], where: 'key = ?', whereArgs: [_defaultsKey], limit: 1);
      if (rows.isEmpty) return;
      final j = jsonDecode((rows.first['value'] as String?) ?? '{}')
          as Map<String, dynamic>;
      for (final l in LabelLayout.values) {
        if (l.name == j['layout'] && l != LabelLayout.custom) defaultLayout = l;
      }
      defaultShowPrice = j['showPrice'] != false;
      defaultShowStore = j['showStore'] != false;
      final d = j['dpi'];
      if (d is int && (d == 203 || d == 300)) printerDpi = d;
    } catch (e) {
      debugPrint('[labels] load defaults failed: $e');
    }
  }

  Future<void> saveDefaults(
      {LabelLayout? layout, bool? showPrice, bool? showStore, int? dpi}) async {
    if (layout != null) defaultLayout = layout;
    if (showPrice != null) defaultShowPrice = showPrice;
    if (showStore != null) defaultShowStore = showStore;
    if (dpi != null) printerDpi = dpi;
    try {
      final db = await DatabaseHelper.instance.database;
      await db.insert(
          'app_kv',
          {
            'key': _defaultsKey,
            'value': jsonEncode({
              'layout': defaultLayout.name,
              'showPrice': defaultShowPrice,
              'showStore': defaultShowStore,
              'dpi': printerDpi,
            })
          },
          conflictAlgorithm: ConflictAlgorithm.replace);
    } catch (e) {
      debugPrint('[labels] save defaults failed: $e');
    }
  }

  // ── Design previews (Settings gallery) ───────────────────────────────────

  final Map<String, Uint8List> _previewCache = {};

  /// A PNG of one design with a sample shoe. Cached, so the gallery opens
  /// instantly the second time.
  Future<Uint8List> designPreview(LabelDesign d, LayoutChoice choice) async {
    final spec = _specFor(choice.layout, choice.customWidthMm, choice.customHeightMm);
    final key = '${d.name}|${spec.widthMm}x${spec.heightMm}|'
        '${choice.showPrice}|${choice.showStore}|$_storeName';
    final hit = _previewCache[key];
    if (hit != null) return hit;
    Uint8List png = Uint8List(0);
    try {
      final bytes = await buildBytes(
        items: [LabelItem.sample()],
        choice: LayoutChoice(
          layout: LabelLayout.custom, // one label, never an A4 sheet
          customWidthMm: spec.widthMm,
          customHeightMm: spec.heightMm,
          showPrice: choice.showPrice,
          showStore: choice.showStore,
          design: d,
        ),
      );
      await for (final page in Printing.raster(bytes, pages: [0], dpi: 140)) {
        png = await page.toPng();
        break;
      }
      if (png.isNotEmpty) _previewCache[key] = png;
    } catch (e) {
      debugPrint('[labels] preview of ${d.name} failed: $e');
    }
    return png;
  }

  LabelSpec _specFor(LabelLayout layout, double? w, double? h) =>
      layout == LabelLayout.custom
          ? LabelSpec((w ?? 50).clamp(20, 200).toDouble(),
              (h ?? 30).clamp(15, 200).toDouble(), false)
          : LabelSpec(layout.widthMm, layout.heightMm, layout.isSheet);

  // small building blocks (all text sizes are MAXIMUMS: a FittedBox shrinks
  // them so nothing can ever overflow the label)

  pw.Widget _fit(pw.Widget child, {pw.Alignment align = pw.Alignment.center}) =>
      pw.FittedBox(fit: pw.BoxFit.scaleDown, alignment: align, child: child);

  pw.Widget _txt(String t, double size, {bool bold = false, PdfColor? color}) =>
      pw.Text(t,
          maxLines: 1,
          style: pw.TextStyle(
              fontSize: size,
              fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              color: color ?? PdfColors.black));

  pw.Widget _ex(int flex, pw.Widget child) =>
      pw.Expanded(flex: flex, child: child);

  /// "left ........ right" on one row; either side may be empty.
  pw.Widget _pair(
    String l,
    String r, {
    required double lSize,
    required double rSize,
    bool lBold = false,
    bool rBold = true,
    int lf = 3,
    int rf = 2,
    PdfColor? color,
  }) {
    final kids = <pw.Widget>[];
    if (l.isNotEmpty) {
      kids.add(pw.Expanded(
          flex: r.isEmpty ? 1 : lf,
          child: _fit(_txt(l, lSize, bold: lBold, color: color),
              align: pw.Alignment.centerLeft)));
    }
    if (r.isNotEmpty) {
      kids.add(pw.Expanded(
          flex: l.isEmpty ? 1 : rf,
          child: _fit(_txt(r, rSize, bold: rBold, color: color),
              align: pw.Alignment.centerRight)));
    }
    if (kids.isEmpty) return pw.SizedBox();
    return pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center, children: kids);
  }

  bool _canDraw(Barcode bc, String data) {
    try {
      bc.make(data, width: 100, height: 40).toList();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// The barcode, with its number printed underneath (digits = true).
  pw.Widget _bars(LabelItem it, double s,
      {bool digits = true, double hPad = 1.5, bool bigDigits = false}) {
    final code = it.barcode.trim();
    if (code.isEmpty) return pw.SizedBox();
    // Normal text codes (our article-colour-size barcodes): drawn by us,
    // sharp and as thick as the label allows.
    if (!BarcodeUtils.isValidEan13(code) && Code128.canEncode(code)) {
      return _crispBars(code, s,
          digits: digits, hPad: hPad, bigDigits: bigDigits);
    }
    final bc = BarcodeUtils.isValidEan13(code) ? Barcode.ean13() : Barcode.code128();
    if (!_canDraw(bc, code)) {
      return pw.Center(child: _fit(_txt(code, 9 * s)));
    }
    return pw.Padding(
      padding: pw.EdgeInsets.symmetric(horizontal: hPad * s * _mm),
      child: pw.BarcodeWidget(
        barcode: bc,
        data: code,
        drawText: digits,
        textStyle: pw.TextStyle(fontSize: 6.5 * s),
        textPadding: 0.6 * s,
      ),
    );
  }

  /// Code 128 drawn bar by bar. Every bar is a WHOLE number of printer dots
  /// (203 dpi: 2 dots = 0.25 mm), so nothing is blurred or uneven, and the
  /// bars are as thick as the label width allows. A free zone is kept on
  /// both sides, and the bars use the full height of their box.
  pw.Widget _crispBars(String code, double s,
      {required bool digits, required double hPad, bool bigDigits = false}) {
    final bits = Code128.modules(code);
    final dpi = printerDpi.toDouble();
    return pw.Padding(
      padding: pw.EdgeInsets.symmetric(horizontal: hPad * 0.4 * s * _mm),
      child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Expanded(
              child: pw.CustomPaint(
                size: const PdfPoint(double.infinity, double.infinity),
                painter: (PdfGraphics canvas, PdfPoint size) {
                  final dot = 72.0 / dpi; // one printer dot, in points
                  const quiet = 6; // free modules kept at each end
                  final availDots = (size.x / dot).floor();
                  var k = availDots ~/ (bits.length + 2 * quiet);
                  var fitted = true;
                  if (k < 1) {
                    k = 1;
                    fitted = false;
                  }
                  var mod = k * dot;
                  if (bits.length * mod > size.x) {
                    // label too narrow: shrink to fit (less sharp)
                    mod = size.x / bits.length;
                    fitted = false;
                  }
                  final width = bits.length * mod;
                  var x0 = (size.x - width) / 2;
                  if (fitted) x0 = (x0 / dot).floor() * dot;
                  canvas.setFillColor(PdfColors.black);
                  var i = 0;
                  while (i < bits.length) {
                    if (bits.codeUnitAt(i) == 49) {
                      var j = i;
                      while (j < bits.length && bits.codeUnitAt(j) == 49) {
                        j++;
                      }
                      canvas.drawRect(x0 + i * mod, 0, (j - i) * mod, size.y);
                      i = j;
                    } else {
                      i++;
                    }
                  }
                  canvas.fillPath();
                },
              ),
            ),
            if (digits && bigDigits) ...[
              // Scan-safe label: a little air under the bars, then the
              // number big and bold so it can be read (and typed) easily.
              pw.SizedBox(height: 0.7 * s * _mm),
              pw.Container(
                  height: 4.8 * s * _mm,
                  alignment: pw.Alignment.center,
                  child: _fit(_txt(code, 12 * s, bold: true))),
            ] else if (digits)
              pw.Container(
                  height: 3.4 * s * _mm,
                  alignment: pw.Alignment.center,
                  child: _fit(_txt(code, 9 * s, bold: true))),
          ]),
    );
  }

  pw.Widget _frame(LabelSpec layout, double s, pw.Widget child,
          {double padH = 2.2, double padV = 1.3}) =>
      pw.Container(
        width: layout.widthMm * _mm,
        height: layout.heightMm * _mm,
        padding: pw.EdgeInsets.symmetric(
            horizontal: padH * s * _mm, vertical: padV * s * _mm),
        decoration: layout.isSheet
            ? pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.grey300, width: 0.3))
            : null,
        child: child,
      );

  pw.Widget _col(List<pw.Widget> kids) =>
      pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: kids);

  pw.Widget _label(
    LabelItem it,
    LabelSpec layout, {
    required bool showPrice,
    required bool showStore,
    required LabelDesign design,
  }) {
    final s = math
        .min(layout.widthMm / 50, layout.heightMm / 30)
        .clamp(0.5, 3.0)
        .toDouble();
    final art = it.article.trim().isNotEmpty ? it.article.trim() : it.name.trim();
    final colour = it.color.trim().toUpperCase();
    final size = it.size.trim();
    final priceTxt = showPrice
        ? 'RS ${it.price.toStringAsFixed(0)}'
            '${it.unit != 'pcs' && it.unit.isNotEmpty ? ' / ${it.unit}' : ''}'
        : '';
    final store =
        (showStore && _storeName.isNotEmpty) ? _storeName.toUpperCase() : '';
    final white = PdfColors.white;

    switch (design) {
      // ── 0 ── scan-safe: store name on top, then a long barcode of normal
      //        height, then the number in big bold digits, then the rest
      case LabelDesign.scanSafe:
        return _frame(
            layout,
            s,
            _col([
              if (store.isNotEmpty) _ex(3, _fit(_txt(store, 11 * s, bold: true))),
              pw.SizedBox(height: 0.8 * s * _mm),
              _ex(9, _bars(it, s, digits: true, hPad: 1, bigDigits: true)),
              pw.SizedBox(height: 0.8 * s * _mm),
              _ex(4, _pair(art, colour, lSize: 14 * s, lBold: true, rSize: 13 * s)),
              _ex(5, _pair(priceTxt, size, lSize: 15 * s, lBold: true, rSize: 20 * s)),
            ]),
            padH: 1.6,
            padV: 1.0);

      // ── 1 ── name, price and barcode (the old general-store label)
      case LabelDesign.simple:
        return _frame(
            layout,
            s,
            _col([
              if (store.isNotEmpty) _ex(2, _fit(_txt(store, 6 * s))),
              _ex(3, _fit(_txt(it.name.trim().isEmpty ? art : it.name.trim(), 9 * s, bold: true))),
              if (priceTxt.isNotEmpty)
                _ex(3, _fit(_txt(priceTxt, 10 * s, bold: true))),
              _ex(9, _bars(it, s)),
            ]),
            padH: 2, padV: 1.2);

      // ── 2 ── barcode with its number, article, colour, price, size
      case LabelDesign.standard:
        return _frame(
            layout,
            s,
            _col([
              if (store.isNotEmpty) _ex(2, _fit(_txt(store, 8 * s, bold: true))),
              _ex(8, _bars(it, s)),
              _ex(4, _pair(art, colour, lSize: 14 * s, lBold: true, rSize: 12 * s)),
              _ex(4, _pair(priceTxt, size, lSize: 12 * s, lBold: true, rSize: 18 * s)),
            ]));

      // ── 3 ── like the printed shoe-box sticker
      case LabelDesign.sticker:
        return _frame(
            layout,
            s,
            _col([
              if (store.isNotEmpty) _ex(2, _fit(_txt(store, 9.5 * s, bold: true))),
              _ex(6, _bars(it, s, digits: false, hPad: 2.5)),
              _ex(3, _pair(art, colour, lSize: 7.5 * s, rSize: 10.5 * s)),
              _ex(4, _pair(priceTxt, size, lSize: 10.5 * s, lBold: true, rSize: 17 * s)),
            ]));

      // ── 4 ── article number in big letters
      case LabelDesign.bigArticle:
        return _frame(
            layout,
            s,
            _col([
              if (store.isNotEmpty) _ex(2, _fit(_txt(store, 7 * s))),
              _ex(6, _fit(_txt(art, 24 * s, bold: true))),
              _ex(4, _pair(colour, size, lSize: 13 * s, lBold: true, rSize: 13 * s, lf: 1, rf: 1)),
              _ex(7, _bars(it, s)),
              if (priceTxt.isNotEmpty)
                _ex(4, _fit(_txt(priceTxt, 14 * s, bold: true))),
            ]));

      // ── 5 ── big price first, size beside it
      case LabelDesign.priceFirst:
        return _frame(
            layout,
            s,
            _col([
              if (store.isNotEmpty) _ex(2, _fit(_txt(store, 7 * s))),
              _ex(7, _pair(priceTxt, size, lSize: 26 * s, lBold: true, rSize: 22 * s, lf: 3, rf: 2)),
              _ex(4, _pair(art, colour, lSize: 11 * s, lBold: true, rSize: 11 * s)),
              _ex(7, _bars(it, s)),
            ]));

      // ── 6 ── size in a black box on the left
      case LabelDesign.sizeBadge:
        return _frame(
            layout,
            s,
            _col([
              if (store.isNotEmpty) _ex(2, _fit(_txt(store, 8 * s, bold: true))),
              _ex(
                  12,
                  pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                      children: [
                        if (size.isNotEmpty)
                          pw.Expanded(
                              flex: 2,
                              child: pw.Container(
                                  alignment: pw.Alignment.center,
                                  padding: pw.EdgeInsets.all(0.8 * s * _mm),
                                  decoration: pw.BoxDecoration(
                                      color: PdfColors.black,
                                      borderRadius: pw.BorderRadius.all(
                                          pw.Radius.circular(1.2 * s * _mm))),
                                  child: _fit(_txt(size, 28 * s,
                                      bold: true, color: white)))),
                        if (size.isNotEmpty) pw.SizedBox(width: 1.8 * s * _mm),
                        pw.Expanded(
                            flex: 5,
                            child: _col([
                              _ex(4, _fit(_txt(art, 14 * s, bold: true), align: pw.Alignment.centerLeft)),
                              if (colour.isNotEmpty)
                                _ex(3, _fit(_txt(colour, 12 * s, bold: true), align: pw.Alignment.centerLeft)),
                              if (priceTxt.isNotEmpty)
                                _ex(3, _fit(_txt(priceTxt, 12 * s, bold: true), align: pw.Alignment.centerLeft)),
                            ])),
                      ])),
              pw.SizedBox(height: 0.8 * s * _mm),
              _ex(8, _bars(it, s)),
            ]));

      // ── 7 ── article, barcode and price only
      case LabelDesign.minimal:
        return _frame(
            layout,
            s,
            _col([
              if (store.isNotEmpty) _ex(2, _fit(_txt(store, 8 * s, bold: true))),
              _ex(3, _fit(_txt(art, 9 * s))),
              _ex(11, _bars(it, s)),
              if (priceTxt.isNotEmpty)
                _ex(5, _fit(_txt(priceTxt, 15 * s, bold: true))),
            ]));

      // ── 8 ── rows separated by thin lines
      case LabelDesign.lines:
        final line = pw.Divider(height: 1.6 * s, thickness: 0.4, color: PdfColors.grey700);
        return _frame(
            layout,
            s,
            _col([
              if (store.isNotEmpty) ...[
                _ex(2, _fit(_txt(store, 8 * s, bold: true))),
                line,
              ],
              _ex(4, _pair(art, colour, lSize: 13 * s, lBold: true, rSize: 12 * s)),
              line,
              _ex(8, _bars(it, s)),
              line,
              _ex(4, _pair(priceTxt, size, lSize: 12 * s, lBold: true, rSize: 16 * s)),
            ]));

      // ── 9 ── border with a black header band
      case LabelDesign.boxed:
        return _frame(
            layout,
            s,
            pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                children: [
                  pw.Expanded(
                      child: pw.Container(
                          decoration: pw.BoxDecoration(
                              border: pw.Border.all(
                                  color: PdfColors.black, width: 0.9)),
                          child: _col([
              if (store.isNotEmpty) _ex(2, _fit(_txt(store, 8 * s, bold: true))),
                            _ex(
                                4,
                                pw.Container(
                                    color: PdfColors.black,
                                    padding: pw.EdgeInsets.symmetric(
                                        horizontal: 1.5 * s * _mm,
                                        vertical: 0.3 * s * _mm),
                                    child: _pair(art, colour,
                                        lSize: 13 * s,
                                        lBold: true,
                                        rSize: 12 * s,
                                        color: white))),
                            _ex(8, _bars(it, s)),
                            _ex(
                                4,
                                pw.Padding(
                                    padding: pw.EdgeInsets.symmetric(
                                        horizontal: 1.5 * s * _mm),
                                    child: _pair(priceTxt, size,
                                        lSize: 12 * s,
                                        lBold: true,
                                        rSize: 16 * s))),
                          ]))),
                ]),
            padH: 1, padV: 0.8);

      // ── 10 ── price in a black tag, size in an outlined box
      case LabelDesign.priceTag:
        return _frame(
            layout,
            s,
            _col([
              if (store.isNotEmpty) _ex(2, _fit(_txt(store, 8 * s, bold: true))),
              _ex(
                  7,
                  pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                      children: [
                        if (priceTxt.isNotEmpty)
                          pw.Expanded(
                              flex: 3,
                              child: pw.Container(
                                  alignment: pw.Alignment.center,
                                  padding: pw.EdgeInsets.symmetric(
                                      horizontal: 1.2 * s * _mm),
                                  decoration: pw.BoxDecoration(
                                      color: PdfColors.black,
                                      borderRadius: pw.BorderRadius.all(
                                          pw.Radius.circular(1.5 * s * _mm))),
                                  child: _fit(_txt(priceTxt, 20 * s,
                                      bold: true, color: white)))),
                        if (priceTxt.isNotEmpty && size.isNotEmpty)
                          pw.SizedBox(width: 1.5 * s * _mm),
                        if (size.isNotEmpty)
                          pw.Expanded(
                              flex: 2,
                              child: pw.Container(
                                  alignment: pw.Alignment.center,
                                  padding: pw.EdgeInsets.all(0.6 * s * _mm),
                                  decoration: pw.BoxDecoration(
                                      border: pw.Border.all(
                                          color: PdfColors.black, width: 1),
                                      borderRadius: pw.BorderRadius.all(
                                          pw.Radius.circular(1.5 * s * _mm))),
                                  child: _fit(_txt(size, 22 * s, bold: true)))),
                      ])),
              pw.SizedBox(height: 0.6 * s * _mm),
              _ex(4, _pair(art, colour, lSize: 12 * s, lBold: true, rSize: 12 * s)),
              _ex(8, _bars(it, s)),
            ]));

      // ── 11 ── black band with colour and size
      case LabelDesign.colourBand:
        return _frame(
            layout,
            s,
            _col([
              if (store.isNotEmpty) _ex(2, _fit(_txt(store, 8 * s, bold: true))),
              if (colour.isNotEmpty || size.isNotEmpty)
                _ex(
                    4,
                    pw.Container(
                        color: PdfColors.black,
                        padding: pw.EdgeInsets.symmetric(
                            horizontal: 1.6 * s * _mm, vertical: 0.3 * s * _mm),
                        child: _pair(colour, size,
                            lSize: 14 * s,
                            lBold: true,
                            rSize: 14 * s,
                            lf: 3,
                            rf: 2,
                            color: white))),
              _ex(5, _fit(_txt(art, 16 * s, bold: true))),
              _ex(8, _bars(it, s)),
              if (priceTxt.isNotEmpty)
                _ex(4, _fit(_txt(priceTxt, 14 * s, bold: true))),
            ]),
            padH: 1.4, padV: 1);

      // ── 12 ── for small labels: three tight rows
      case LabelDesign.compact:
        return _frame(
            layout,
            s,
            _col([
              if (store.isNotEmpty) _ex(2, _fit(_txt(store, 8 * s, bold: true))),
              _ex(4, _pair(art, size, lSize: 12 * s, lBold: true, rSize: 14 * s)),
              _ex(3, _pair(colour, priceTxt, lSize: 10 * s, lBold: true, rSize: 11 * s, lf: 1, rf: 1)),
              _ex(9, _bars(it, s)),
            ]),
            padH: 1.6, padV: 1);

      // ── 13 ── everything centered
      case LabelDesign.centered:
        final line2 = [colour, size].where((e) => e.isNotEmpty).join('   •   ');
        return _frame(
            layout,
            s,
            _col([
              if (store.isNotEmpty) _ex(2, _fit(_txt(store, 7 * s))),
              _ex(4, _fit(_txt(art, 15 * s, bold: true))),
              if (line2.isNotEmpty) _ex(4, _fit(_txt(line2, 13 * s, bold: true))),
              _ex(7, _bars(it, s)),
              if (priceTxt.isNotEmpty)
                _ex(4, _fit(_txt(priceTxt, 14 * s, bold: true))),
            ]));
    }
  }

  Future<pw.Document> build({
    required List<LabelItem> items,
    required LabelLayout layout,
    bool showPrice = true,
    bool showStore = true,
    double? customWidthMm,
    double? customHeightMm,
    LabelDesign? design,
  }) async {
    await _loadFonts();
    final spec = _specFor(layout, customWidthMm, customHeightMm);
    final dsg = design ?? currentDesign;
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
              _label(it, spec,
                  showPrice: showPrice, showStore: showStore, design: dsg),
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
          build: (_) => _label(it, spec,
              showPrice: showPrice, showStore: showStore, design: dsg),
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
      design: choice.design,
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
        design: choice.design,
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

  /// One test label with the saved design, size and printer dpi, to check
  /// that the shop scanner reads it (Settings → Barcodes & Labels).
  Future<void> printTestLabel() async {
    await _loadFonts();
    await printLabels(
      items: [
        LabelItem(
            name: 'Test Shoe',
            price: 1199,
            unit: 'pcs',
            barcode: '411085-GY-17',
            copies: 2,
            article: 'SQ-31',
            color: 'Grey',
            size: '17'),
      ],
      choice: LayoutChoice(
          layout: defaultLayout,
          showPrice: defaultShowPrice,
          showStore: defaultShowStore),
    );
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
        design: choice.design,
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

  /// null = the design saved as the shop's last choice.
  final LabelDesign? design;
  const LayoutChoice({
    required this.layout,
    this.showPrice = true,
    this.showStore = true,
    this.customWidthMm,
    this.customHeightMm,
    this.design,
  });
}
