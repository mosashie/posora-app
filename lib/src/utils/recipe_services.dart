// lib/src/utils/recipe_services.dart

import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:get/get.dart';
import 'package:posora/src/controllers/settings_controller.dart';
import 'package:posora/src/models/app_models.dart';
import 'package:posora/src/services/receipt_paper_service.dart';
import 'package:posora/src/services/shop_contact_service.dart';
import 'package:posora/src/services/store_logo_service.dart';
import 'package:flutter/material.dart' show Color, debugPrint, Icon, Icons;

class ReceiptService {
  ReceiptService._();
  static final ReceiptService instance = ReceiptService._();

  pw.Font? _regular;
  pw.Font? _bold;

  Future<void> _loadFonts() async {
    if (_regular != null) return;
    try {
      final regData =
          await rootBundle.load('assets/fonts/NotoSans-Regular.ttf');
      final boldData = await rootBundle.load('assets/fonts/NotoSans-Bold.ttf');
      _regular = pw.Font.ttf(regData);
      _bold = pw.Font.ttf(boldData);
    } catch (_) {
      _regular = null;
      _bold = null;
    }
  }

  /// Page for roll paper, from Settings → Receipt printer. The side margins
  /// keep the text inside what the printer can really print; the bottom feed
  /// leaves blank paper before the cutter.
  PdfPageFormat get _rollFormat {
    final p = ReceiptPaperService.instance;
    return PdfPageFormat(p.pageWidthPt, double.infinity,
        marginLeft: p.sideMargin.value.toDouble(),
        marginRight: p.sideMargin.value.toDouble(),
        marginTop: 5,
        marginBottom: p.bottomFeed.value.toDouble());
  }

  /// A test strip: a box exactly as wide as the printable area, sample lines
  /// and the footer. If the box is complete and the last line is whole, the
  /// settings are right.
  Future<void> printTestPage() async {
    try {
      await _loadFonts();
      await ReceiptPaperService.instance.load();
      final ps = ReceiptPaperService.instance;
      final doc = pw.Document();
      doc.addPage(pw.Page(
        pageFormat: _rollFormat,
        build: (ctx) {
          pw.TextStyle n(double sz) => _regular != null
              ? pw.TextStyle(font: _regular, fontSize: sz)
              : pw.TextStyle(fontSize: sz);
          pw.TextStyle b(double sz) => _bold != null
              ? pw.TextStyle(font: _bold, fontSize: sz)
              : pw.TextStyle(fontSize: sz, fontWeight: pw.FontWeight.bold);
          return pw.Column(children: [
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(4),
              decoration: pw.BoxDecoration(border: pw.Border.all(width: 1)),
              child: pw.Column(children: [
                pw.Text('PRINT TEST', style: b(10)),
                pw.Text(
                    'Paper ${ps.paperMm.value} mm, side margin ${ps.sideMargin.value} pt',
                    style: n(7)),
                pw.SizedBox(height: 4),
                pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text('<-- LEFT', style: n(7)),
                      pw.Text('RIGHT -->', style: n(7)),
                    ]),
                pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text('china - Brown - 40', style: n(8)),
                      pw.Text('Rs 59999', style: b(8)),
                    ]),
                pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text('TOTAL', style: b(9.5)),
                      pw.Text('Rs 119998', style: b(9.5)),
                    ]),
              ]),
            ),
            pw.SizedBox(height: 4),
            pw.Text('The box must be complete on all 4 sides,',
                style: n(7), textAlign: pw.TextAlign.center),
            pw.Text('and the last line below must be whole.',
                style: n(7), textAlign: pw.TextAlign.center),
            pw.SizedBox(height: 3),
            _footer(6),
          ]);
        },
      ));
      final bytes = await doc.save();
      final printers = await Printing.listPrinters();
      if (printers.isEmpty) {
        _info('🖨️ No Printer Found',
            'No printer is connected.\nPlease connect a printer and try again.');
        return;
      }
      await Future.delayed(const Duration(milliseconds: 150));
      await Printing.layoutPdf(
          onLayout: (_) async => bytes, name: 'Receipt-test');
    } catch (e) {
      _err('Print failed', e.toString());
    }
  }

  // ── FIXED: save bytes first, check printer, delay, then print ─────────────
  Future<void> printReceipt({
    required SaleModel sale,
    required List<SaleItemModel> items,
    CustomerModel? customer,
  }) async {
    debugPrint("🖨️ printReceipt() called");
    try {
      await _loadFonts();
      final doc = await _buildPdf(sale: sale, items: items, customer: customer);
      final bytes = await doc.save(); // ← save BEFORE layoutPdf
      debugPrint("✅ PDF built (${bytes.length} bytes)");

      // Check if printer is available — show friendly message if not
      final printers = await Printing.listPrinters();
      debugPrint("🖨️ Found ${printers.length} printer(s)");
      if (printers.isEmpty) {
        _info('🖨️ No Printer Found',
            'No printer is connected.\nPlease connect a printer and try again.');
        return;
      }

      // Release main thread so macOS print panel can get focus
      await Future.delayed(const Duration(milliseconds: 150));

      await Printing.layoutPdf(
        onLayout: (_) async =>
            bytes, // ← pre-saved bytes, no rebuild inside callback
        name: 'Receipt-${sale.invoiceNo}',
      );
      debugPrint("✅ Print done");
    } on PlatformException catch (e) {
      debugPrint("❌ PlatformException: ${e.message}");
      _err('Print failed', e.message ?? e.toString());
    } on MissingPluginException catch (e) {
      debugPrint("❌ MissingPluginException: $e");
      _err('Print failed (plugin missing)', e.toString());
    } catch (e, stack) {
      debugPrint("❌ Unknown error: $e\n$stack");
      _err('Print failed', e.toString());
    }
  }

  Future<void> savePdf({
    required SaleModel sale,
    required List<SaleItemModel> items,
    CustomerModel? customer,
  }) async {
    try {
      await _loadFonts();
      final doc = await _buildPdf(sale: sale, items: items, customer: customer);
      final bytes = await doc.save();
      await _saveAndOpen(bytes, 'Receipt-${sale.invoiceNo}.pdf');
    } catch (e) {
      _err('Save failed', e.toString());
    }
  }

  Future<pw.Document> _buildPdf({
    required SaleModel sale,
    required List<SaleItemModel> items,
    CustomerModel? customer,
  }) async {
    final s = _settings;
    final doc = pw.Document();

    // Roll-paper width, as short as the receipt needs (saves paper).
    await ReceiptPaperService.instance.load();
    final fmt = _rollFormat;

    doc.addPage(pw.Page(
      pageFormat: fmt,
      build: (pw.Context ctx) {
        pw.TextStyle n(double size) => _regular != null
            ? pw.TextStyle(font: _regular, fontSize: size)
            : pw.TextStyle(fontSize: size);
        pw.TextStyle b(double size) => _bold != null
            ? pw.TextStyle(font: _bold, fontSize: size)
            : pw.TextStyle(fontSize: size, fontWeight: pw.FontWeight.bold);

        // Header: logo, store name, address and the shop's numbers (1 or 2).
        // The bottom carries one number only: the software line.

        return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              if (StoreLogoService.instance.hasLogo) _logoWidget(),
              pw.Text(s.businessName,
                  style: b(10.5), textAlign: pw.TextAlign.center),
              if (s.address.isNotEmpty)
                pw.Text('Address: ${s.address}',
                    style: n(6.5), textAlign: pw.TextAlign.center),
              _topPhones(s, n(7)),
              pw.SizedBox(height: 2),
              pw.Divider(thickness: 0.5, height: 3),
              pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('Inv: ${sale.invoiceNo}', style: b(8)),
                    pw.Text(
                        '${_fmtDate(sale.createdAt)}, ${_fmtTime(sale.createdAt)}',
                        style: n(7)),
                  ]),
              if (customer != null && customer.id != 'walk-in')
                _r('Customer:', customer.name, n(8), b(8)),
              pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('Pay: ${sale.paymentMethod}', style: n(7.5)),
                    if (sale.userName.isNotEmpty)
                      pw.Text('By: ${sale.userName}', style: n(7)),
                  ]),
              pw.Divider(thickness: 0.5, height: 4),
              pw.Row(children: [
                pw.Expanded(flex: 5, child: pw.Text('Item', style: b(7.5))),
                pw.SizedBox(
                    width: 22,
                    child: pw.Text('Qty',
                        style: b(7.5), textAlign: pw.TextAlign.center)),
                pw.SizedBox(
                    width: 50,
                    child: pw.Text('Amount',
                        style: b(7.5), textAlign: pw.TextAlign.right)),
              ]),
              pw.Divider(thickness: 0.3, height: 3),
              ...items.map((item) => pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(vertical: 0.8),
                    child: pw.Row(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Expanded(
                              flex: 5,
                              child: pw.Text(item.productName, style: n(8))),
                          pw.SizedBox(
                              width: 22,
                              child: pw.Text('${item.quantity.abs()}',
                                  style: n(8), textAlign: pw.TextAlign.center)),
                          pw.SizedBox(
                              width: 50,
                              child: pw.Text(
                                  item.subtotal.abs().toStringAsFixed(0),
                                  style: b(8),
                                  textAlign: pw.TextAlign.right)),
                        ]),
                  )),
              pw.Divider(thickness: 0.5, height: 4),
              _r('Subtotal:', 'Rs ${sale.subtotal.abs().toStringAsFixed(0)}',
                  n(8), b(8)),
              if (sale.discountAmount > 0)
                _r(
                    // A Rs discount is only labelled with % when it is a
                    // round percent of the bill.
                    (sale.discountPct - sale.discountPct.round()).abs() < 0.01
                        ? 'Discount (${sale.discountPct.round()}%):'
                        : 'Discount:',
                    '- Rs ${sale.discountAmount.toStringAsFixed(0)}',
                    n(8),
                    b(8)),
              if (sale.taxAmount > 0)
                _r('GST (${sale.taxPct.toStringAsFixed(0)}%):',
                    '+ Rs ${sale.taxAmount.toStringAsFixed(0)}', n(8), b(8)),
              pw.Divider(thickness: 0.8, height: 5),
              pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('TOTAL', style: b(9.5)),
                    pw.Text('Rs ${sale.total.abs().toStringAsFixed(0)}',
                        style: b(9.5)),
                  ]),
              if (sale.cashReceived > 0) ...[
                _r('Cash Paid:', 'Rs ${sale.cashReceived.toStringAsFixed(0)}',
                    n(8), b(8)),
                if (sale.change > 0)
                  _r('Change:', 'Rs ${sale.change.toStringAsFixed(0)}', n(8),
                      b(8)),
              ],
              pw.Divider(thickness: 0.5, height: 6),
              pw.Text('Thank You for Shopping!',
                  style: b(8), textAlign: pw.TextAlign.center),
              pw.Text('Please visit us again.',
                  style: n(6), textAlign: pw.TextAlign.center),
              pw.SizedBox(height: 2),
              pw.Text('*** ${sale.invoiceNo} ***',
                  style: n(7), textAlign: pw.TextAlign.center),
              pw.SizedBox(height: 3),
              _footer(6),
            ]);
      },
    ));
    return doc;
  }

  /// The shop logo (if one was chosen in Settings), centred, for the top of
  /// a receipt. Returns nothing when there is no logo.
  pw.Widget _logoWidget({double height = 38}) {
    final bytes = StoreLogoService.instance.bytes;
    if (bytes == null) return pw.SizedBox();
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 2),
      child: pw.Center(
        child: pw.Image(pw.MemoryImage(bytes),
            height: height, fit: pw.BoxFit.contain),
      ),
    );
  }

  /// Bottom of EVERY printed document (receipts and statements).
  static const String _footerLine1 = 'Software provided by Mellitron Tech';
  static const String _footerLine2 = '03442324952';
  static const String _footerLine3 = 'www.mellitrontech.com';

  pw.Widget _footer(double size) {
    // Three short lines (they never wrap on a 58 mm roll), normal weight,
    // only 0.5 pt bigger than the other small text.
    final style = _regular != null
        ? pw.TextStyle(font: _regular, fontSize: size + 0.5)
        : pw.TextStyle(fontSize: size + 0.5);
    return pw.Column(children: [
      pw.Text(_footerLine1, style: style, textAlign: pw.TextAlign.center),
      pw.Text(_footerLine2, style: style, textAlign: pw.TextAlign.center),
      pw.Text(_footerLine3, style: style, textAlign: pw.TextAlign.center),
    ]);
  }

  /// The shop's numbers that are filled in (phone 1, phone 2).
  List<String> _phones(AppSettings s) =>
      ShopContactService.instance.numbers(s.phone);

  /// "Tel: 0300... / 0321..." under the address; nothing if no number.
  pw.Widget _topPhones(AppSettings s, pw.TextStyle style) {
    final p = _phones(s);
    if (p.isEmpty) return pw.SizedBox();
    return pw.Text('Tel: ${p.join('  /  ')}',
        style: style, textAlign: pw.TextAlign.center);
  }

  /// Saves a PDF in the Documents folder AND opens it, so the receipt can be
  /// checked on screen without a printer.
  Future<void> _saveAndOpen(List<int> bytes, String fileName) async {
    if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/$fileName');
      await file.writeAsBytes(bytes);
      try {
        if (Platform.isMacOS) {
          await Process.run('open', [file.path]);
        } else if (Platform.isWindows) {
          await Process.run('cmd', ['/c', 'start', '', file.path]);
        } else {
          await Process.run('xdg-open', [file.path]);
        }
      } catch (_) {/* saved anyway */}
      Get.snackbar('💾 PDF Saved', file.path,
          backgroundColor: const Color(0xFF0D2E1F),
          colorText: const Color(0xFF00C896),
          duration: const Duration(seconds: 5),
          snackPosition: SnackPosition.BOTTOM);
    } else {
      await Printing.sharePdf(bytes: Uint8List.fromList(bytes), filename: fileName);
    }
  }

  /// File-name safe version of a customer name.
  String _safe(String v) {
    final t = v.replaceAll(RegExp(r'[^A-Za-z0-9._-]+'), '_');
    return t.isEmpty ? 'customer' : t;
  }

  String _stamp() {
    final n = DateTime.now();
    String t(int v) => v.toString().padLeft(2, '0');
    return '${n.year}${t(n.month)}${t(n.day)}-${t(n.hour)}${t(n.minute)}${t(n.second)}';
  }

  pw.Widget _r(
          String label, String value, pw.TextStyle normal, pw.TextStyle bold) =>
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 0.5),
        child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(label, style: normal),
              pw.Text(value, style: bold),
            ]),
      );

  AppSettings get _settings {
    try {
      final c = Get.find<SettingsController>();
      return AppSettings(
        businessName: c.businessName.value,
        ownerName: c.ownerName.value,
        phone: c.businessPhone.value,
        address: c.businessAddress.value,
        email: c.businessEmail.value,
      );
    } catch (_) {
      return const AppSettings();
    }
  }

  String _fmtDate(DateTime d) {
    const m = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    return '${d.day} ${m[d.month - 1]} ${d.year}';
  }

  String _fmtTime(DateTime d) {
    final h = d.hour.toString().padLeft(2, '0');
    final m = d.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  void _err(String title, String msg) => Get.snackbar(title, msg,
      backgroundColor: const Color(0xFF2A1A1A),
      colorText: const Color(0xFFFF4D6A),
      duration: const Duration(seconds: 3));

  void _info(String title, String msg) => Get.snackbar(title, msg,
      backgroundColor: const Color(0xFF1C2333),
      colorText: const Color(0xFFE8EAF0),
      duration: const Duration(seconds: 4),
      icon: const Icon(Icons.print_disabled_rounded, color: Color(0xFFFF8C42)));

  // ── FIXED: Kata receipt print ─────────────────────────────────────────────

  Future<void> printKataReceipt({
    required CustomerModel customer,
    required KataPaymentModel payment,
    required double remainingBalance,
  }) async {
    try {
      await _loadFonts();
      final doc = await _buildKataReceiptPdf(
          customer: customer,
          payment: payment,
          remainingBalance: remainingBalance);
      final bytes = await doc.save();

      final printers = await Printing.listPrinters();
      if (printers.isEmpty) {
        _info('🖨️ No Printer Found',
            'No printer is connected.\nPlease connect a printer and try again.');
        return;
      }
      await Future.delayed(const Duration(milliseconds: 150));
      await Printing.layoutPdf(
        onLayout: (_) async => bytes,
        name: 'KataReceipt-${customer.name}-${_fmtDate(payment.createdAt)}',
      );
    } catch (e) {
      _err('Print failed', e.toString());
    }
  }

  Future<void> saveKataReceiptPdf({
    required CustomerModel customer,
    required KataPaymentModel payment,
    required double remainingBalance,
  }) async {
    try {
      await _loadFonts();
      final doc = await _buildKataReceiptPdf(
          customer: customer,
          payment: payment,
          remainingBalance: remainingBalance);
      final bytes = await doc.save();
      await _saveAndOpen(bytes, 'KataReceipt-${_safe(customer.name)}-${_stamp()}.pdf');
    } catch (e) {
      _err('Save failed', e.toString());
    }
  }

  // ── FIXED: Kata statement print ───────────────────────────────────────────

  Future<void> printKataStatement({
    required CustomerModel customer,
    required List<KataPaymentModel> transactions,
    required String filterLabel,
  }) async {
    try {
      await _loadFonts();
      final doc = await _buildKataStatementPdf(
          customer: customer,
          transactions: transactions,
          filterLabel: filterLabel);
      final bytes = await doc.save();

      final printers = await Printing.listPrinters();
      if (printers.isEmpty) {
        _info('🖨️ No Printer Found',
            'No printer is connected.\nPlease connect a printer and try again.');
        return;
      }
      await Future.delayed(const Duration(milliseconds: 150));
      await Printing.layoutPdf(
        onLayout: (_) async => bytes,
        name: 'KataStatement-${customer.name}',
      );
    } catch (e) {
      _err('Print failed', e.toString());
    }
  }

  Future<void> saveKataStatementPdf({
    required CustomerModel customer,
    required List<KataPaymentModel> transactions,
    required String filterLabel,
  }) async {
    try {
      await _loadFonts();
      final doc = await _buildKataStatementPdf(
          customer: customer,
          transactions: transactions,
          filterLabel: filterLabel);
      final bytes = await doc.save();
      await _saveAndOpen(bytes, 'KataStatement-${_safe(customer.name)}-${_stamp()}.pdf');
    } catch (e) {
      _err('Save failed', e.toString());
    }
  }

  Future<pw.Document> _buildKataReceiptPdf({
    required CustomerModel customer,
    required KataPaymentModel payment,
    required double remainingBalance,
  }) async {
    final s = _settings;
    final doc = pw.Document();
    await ReceiptPaperService.instance.load();
    final fmt = _rollFormat;
    doc.addPage(pw.Page(
        pageFormat: fmt,
        build: (pw.Context ctx) {
          pw.TextStyle n(double sz) => _regular != null
              ? pw.TextStyle(font: _regular, fontSize: sz)
              : pw.TextStyle(fontSize: sz);
          pw.TextStyle b(double sz) => _bold != null
              ? pw.TextStyle(font: _bold, fontSize: sz)
              : pw.TextStyle(fontSize: sz, fontWeight: pw.FontWeight.bold);
          return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                if (StoreLogoService.instance.hasLogo) _logoWidget(),
                pw.Text(s.businessName,
                    style: b(10.5), textAlign: pw.TextAlign.center),
                if (s.address.isNotEmpty)
                  pw.Text('Address: ${s.address}',
                      style: n(6.5), textAlign: pw.TextAlign.center),
                _topPhones(s, n(7)),
                pw.Divider(thickness: 0.5, height: 5),
                pw.Text('KATA PAYMENT RECEIPT',
                    style: b(9), textAlign: pw.TextAlign.center),
                pw.SizedBox(height: 2),
                _r('Customer:', customer.name, n(8), b(8)),
                if (customer.phone.isNotEmpty)
                  _r('Phone:', customer.phone, n(8), b(8)),
                _r('Date:',
                    '${_fmtDate(payment.createdAt)}, ${_fmtTime(payment.createdAt)}',
                    n(8), b(8)),
                _r('Method:', payment.paymentMethod, n(8), b(8)),
                if (payment.note.isNotEmpty)
                  _r('Note:', payment.note, n(8), b(8)),
                pw.Divider(thickness: 0.8, height: 6),
                pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text('AMOUNT PAID', style: b(9)),
                      pw.Text('Rs ${payment.amount.toStringAsFixed(0)}',
                          style: b(9.5)),
                    ]),
                pw.SizedBox(height: 3),
                pw.Container(
                  padding:
                      const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  decoration: pw.BoxDecoration(
                      border: pw.Border.all(width: 0.5),
                      borderRadius:
                          const pw.BorderRadius.all(pw.Radius.circular(3))),
                  child: pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text('Remaining Kata Balance:', style: n(8)),
                        pw.Text('Rs ${remainingBalance.toStringAsFixed(0)}',
                            style: b(9)),
                      ]),
                ),
                pw.Divider(thickness: 0.5, height: 7),
                pw.Text('Thank You!',
                    style: b(8), textAlign: pw.TextAlign.center),
                pw.Text('Payment recorded successfully.',
                    style: n(7), textAlign: pw.TextAlign.center),
                pw.SizedBox(height: 3),
                _footer(6),
              ]);
        }));
    return doc;
  }

  Future<pw.Document> _buildKataStatementPdf({
    required CustomerModel customer,
    required List<KataPaymentModel> transactions,
    required String filterLabel,
  }) async {
    final s = _settings;
    final doc = pw.Document();
    const fmt = PdfPageFormat.a4;
    final totalKata = transactions
        .where((t) => t.type == TransactionType.kata)
        .fold(0.0, (sum, t) => sum + t.amount);
    final totalPaid = transactions
        .where((t) => t.type == TransactionType.payment)
        .fold(0.0, (sum, t) => sum + t.amount);
    final netBalance = totalKata - totalPaid;
    doc.addPage(pw.MultiPage(
        pageFormat: fmt,
        margin: const pw.EdgeInsets.all(28),
        footer: (pw.Context ctx) => pw.Padding(
              padding: const pw.EdgeInsets.only(top: 10),
              child: _footer(8),
            ),
        build: (pw.Context ctx) {
          pw.TextStyle n(double sz) => _regular != null
              ? pw.TextStyle(font: _regular, fontSize: sz)
              : pw.TextStyle(fontSize: sz);
          pw.TextStyle b(double sz) => _bold != null
              ? pw.TextStyle(font: _bold, fontSize: sz)
              : pw.TextStyle(fontSize: sz, fontWeight: pw.FontWeight.bold);
          return [
            pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        if (StoreLogoService.instance.hasLogo)
                          pw.Padding(
                            padding: const pw.EdgeInsets.only(bottom: 4),
                            child: pw.Image(
                                pw.MemoryImage(StoreLogoService.instance.bytes!),
                                height: 46,
                                fit: pw.BoxFit.contain),
                          ),
                        pw.Text(s.businessName, style: b(18)),
                        if (_phones(s).isNotEmpty)
                          pw.Text(_phones(s).join('  /  '), style: n(10)),
                        if (s.address.isNotEmpty)
                          pw.Text(s.address, style: n(9)),
                      ]),
                  pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        pw.Text('KATA STATEMENT', style: b(14)),
                        pw.Text('Period: $filterLabel', style: n(10)),
                        pw.Text('Generated: ${_fmtDate(DateTime.now())}',
                            style: n(9)),
                      ]),
                ]),
            pw.SizedBox(height: 12),
            pw.Divider(thickness: 1.5),
            pw.SizedBox(height: 10),
            pw.Container(
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                  border: pw.Border.all(width: 0.5),
                  borderRadius:
                      const pw.BorderRadius.all(pw.Radius.circular(4))),
              child: pw.Row(children: [
                pw.Expanded(
                    child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                      pw.Text('Customer:', style: n(9)),
                      pw.Text(customer.name, style: b(12)),
                      pw.Text(customer.phone, style: n(9)),
                    ])),
                pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      _r2('Total Kata:', 'Rs ${totalKata.toStringAsFixed(0)}',
                          n(9), b(9)),
                      _r2('Total Paid:', 'Rs ${totalPaid.toStringAsFixed(0)}',
                          n(9), b(9)),
                      _r2('Net Balance:', 'Rs ${netBalance.toStringAsFixed(0)}',
                          n(9), b(11)),
                    ]),
              ]),
            ),
            pw.SizedBox(height: 14),
            pw.Container(
              padding:
                  const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              color: const PdfColor(0.2, 0.2, 0.2),
              child: pw.Row(children: [
                pw.Expanded(
                    flex: 2,
                    child: pw.Text('Date',
                        style: pw.TextStyle(
                            font: _bold, fontSize: 9, color: PdfColors.white))),
                pw.Expanded(
                    flex: 2,
                    child: pw.Text('Type',
                        style: pw.TextStyle(
                            font: _bold, fontSize: 9, color: PdfColors.white))),
                pw.Expanded(
                    flex: 2,
                    child: pw.Text('Method',
                        style: pw.TextStyle(
                            font: _bold, fontSize: 9, color: PdfColors.white))),
                pw.Expanded(
                    flex: 2,
                    child: pw.Text('Note',
                        style: pw.TextStyle(
                            font: _bold, fontSize: 9, color: PdfColors.white))),
                pw.SizedBox(
                    width: 80,
                    child: pw.Text('Amount',
                        textAlign: pw.TextAlign.right,
                        style: pw.TextStyle(
                            font: _bold, fontSize: 9, color: PdfColors.white))),
              ]),
            ),
            ...transactions.asMap().entries.map((e) {
              final i = e.key;
              final txn = e.value;
              final isPayment = txn.type == TransactionType.payment;
              final bg =
                  i.isEven ? const PdfColor(0.96, 0.96, 0.96) : PdfColors.white;
              return pw.Container(
                  color: bg,
                  padding:
                      const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                  child: pw.Row(children: [
                    pw.Expanded(
                        flex: 2,
                        child: pw.Text(_fmtDate(txn.createdAt), style: n(8))),
                    pw.Expanded(
                        flex: 2,
                        child: pw.Text(isPayment ? 'Payment' : 'Kata Credit',
                            style: n(8))),
                    pw.Expanded(
                        flex: 2,
                        child: pw.Text(txn.paymentMethod, style: n(8))),
                    pw.Expanded(
                        flex: 2,
                        child: pw.Text(txn.note.isNotEmpty ? txn.note : '-',
                            style: n(8))),
                    pw.SizedBox(
                        width: 80,
                        child: pw.Text(
                            '${isPayment ? "+" : "-"} Rs ${txn.amount.toStringAsFixed(0)}',
                            textAlign: pw.TextAlign.right,
                            style: pw.TextStyle(
                                font: _bold,
                                fontSize: 9,
                                color: isPayment
                                    ? const PdfColor(0.0, 0.7, 0.4)
                                    : const PdfColor(0.9, 0.2, 0.2)))),
                  ]));
            }),
            pw.SizedBox(height: 10),
            pw.Divider(thickness: 1),
            pw.Row(mainAxisAlignment: pw.MainAxisAlignment.end, children: [
              pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    _r2('Total Kata (Credit):',
                        'Rs ${totalKata.toStringAsFixed(0)}', n(10), b(10)),
                    _r2('Total Paid:', 'Rs ${totalPaid.toStringAsFixed(0)}',
                        n(10), b(10)),
                    pw.Divider(thickness: 0.5),
                    _r2('Balance Due:', 'Rs ${netBalance.toStringAsFixed(0)}',
                        n(11), b(12)),
                  ]),
            ]),
          ];
        }));
    return doc;
  }

  pw.Widget _r2(
          String l, String v, pw.TextStyle nl, pw.TextStyle bl) =>
      pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 2),
          child: pw.Row(children: [
            pw.Text(l, style: nl),
            pw.SizedBox(width: 8),
            pw.Text(v, style: bl)
          ]));
}
