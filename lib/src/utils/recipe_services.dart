// lib/src/utils/recipe_services.dart

import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:get/get.dart';
import 'package:posora/src/controllers/settings_controller.dart';
import 'package:posora/src/models/app_models.dart';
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

      if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
        final bytes = await doc.save();
        final dir = await getApplicationDocumentsDirectory();
        final name = 'Receipt-${sale.invoiceNo}.pdf';
        final file = File('${dir.path}/$name');
        await file.writeAsBytes(bytes);
        Get.snackbar('💾 PDF Saved', '${dir.path}/$name',
            backgroundColor: const Color(0xFF0D2E1F),
            colorText: const Color(0xFF00C896),
            duration: const Duration(seconds: 4),
            snackPosition: SnackPosition.BOTTOM);
      } else {
        final bytes = await doc.save();
        await Printing.sharePdf(
            bytes: bytes, filename: 'Receipt-${sale.invoiceNo}.pdf');
      }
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

    const double baseHeight = 320;
    const double itemHeight = 18;
    final double totalHeight = baseHeight + (items.length * itemHeight);
    final fmt = PdfPageFormat(226, totalHeight, marginAll: 10);

    doc.addPage(pw.Page(
      pageFormat: fmt,
      build: (pw.Context ctx) {
        pw.TextStyle n(double size) => _regular != null
            ? pw.TextStyle(font: _regular, fontSize: size)
            : pw.TextStyle(fontSize: size);
        pw.TextStyle b(double size) => _bold != null
            ? pw.TextStyle(font: _bold, fontSize: size)
            : pw.TextStyle(fontSize: size, fontWeight: pw.FontWeight.bold);

        return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Text(s.businessName,
                  style: b(15), textAlign: pw.TextAlign.center),
              if (s.phone.isNotEmpty)
                pw.Text('Tel: ${s.phone}',
                    style: n(9), textAlign: pw.TextAlign.center),
              if (s.ownerName.isNotEmpty)
                pw.Text(s.ownerName,
                    style: n(8), textAlign: pw.TextAlign.center),
              if (s.address.isNotEmpty)
                pw.Text(s.address, style: n(7), textAlign: pw.TextAlign.center),
              pw.SizedBox(height: 5),
              pw.Divider(thickness: 1),
              pw.SizedBox(height: 3),
              // Invoice number + date/time on one line, as requested
              pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('Invoice: ${sale.invoiceNo}', style: b(9)),
                    pw.Text(
                        '${_fmtDate(sale.createdAt)}, ${_fmtTime(sale.createdAt)}',
                        style: n(8)),
                  ]),
              if (customer != null && customer.id != 'walk-in') ...[
                pw.SizedBox(height: 1),
                _r('Customer:', customer.name, n(9), b(9)),
              ],
              pw.SizedBox(height: 1),
              _r('Payment:', sale.paymentMethod, n(9), b(9)),
              pw.SizedBox(height: 4),
              pw.Divider(thickness: 1),
              pw.SizedBox(height: 3),
              pw.Row(children: [
                pw.Expanded(flex: 5, child: pw.Text('Item', style: b(8))),
                pw.SizedBox(
                    width: 24,
                    child: pw.Text('Qty',
                        style: b(8), textAlign: pw.TextAlign.center)),
                pw.SizedBox(
                    width: 54,
                    child: pw.Text('Amount',
                        style: b(8), textAlign: pw.TextAlign.right)),
              ]),
              pw.SizedBox(height: 2),
              pw.Divider(thickness: 0.5),
              ...items.map((item) => pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(vertical: 2),
                    child: pw.Row(children: [
                      pw.Expanded(
                          flex: 5,
                          child: pw.Text(item.productName, style: n(9))),
                      pw.SizedBox(
                          width: 24,
                          child: pw.Text('${item.quantity.abs()}',
                              style: n(9), textAlign: pw.TextAlign.center)),
                      pw.SizedBox(
                          width: 54,
                          child: pw.Text(item.subtotal.abs().toStringAsFixed(0),
                              style: b(9), textAlign: pw.TextAlign.right)),
                    ]),
                  )),
              pw.SizedBox(height: 4),
              pw.Divider(thickness: 0.5),
              pw.SizedBox(height: 3),
              _r('Subtotal:', 'Rs ${sale.subtotal.abs().toStringAsFixed(0)}',
                  n(9), b(9)),
              if (sale.discountAmount > 0)
                _r(
                    'Discount (${sale.discountPct.toStringAsFixed(0)}%):',
                    '- Rs ${sale.discountAmount.toStringAsFixed(0)}',
                    n(9),
                    b(9)),
              if (sale.taxAmount > 0)
                _r('GST (${sale.taxPct.toStringAsFixed(0)}%):',
                    '+ Rs ${sale.taxAmount.toStringAsFixed(0)}', n(9), b(9)),
              pw.SizedBox(height: 3),
              pw.Divider(thickness: 1),
              pw.SizedBox(height: 2),
              pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('TOTAL', style: b(14)),
                    pw.Text('Rs ${sale.total.abs().toStringAsFixed(0)}',
                        style: b(14)),
                  ]),
              pw.SizedBox(height: 2),
              if (sale.cashReceived > 0) ...[
                _r('Cash Paid:', 'Rs ${sale.cashReceived.toStringAsFixed(0)}',
                    n(9), b(9)),
                if (sale.change > 0)
                  _r('Change:', 'Rs ${sale.change.toStringAsFixed(0)}', n(9),
                      b(9)),
              ],
              pw.SizedBox(height: 8),
              pw.Divider(thickness: 1),
              pw.SizedBox(height: 6),
              pw.Text('Thank You for Shopping!',
                  style: b(11), textAlign: pw.TextAlign.center),
              pw.SizedBox(height: 2),
              pw.Text('Please visit us again.',
                  style: n(9), textAlign: pw.TextAlign.center),
              if (s.phone.isNotEmpty)
                pw.Text('Contact: ${s.phone}',
                    style: n(7), textAlign: pw.TextAlign.center),
              pw.SizedBox(height: 6),
              pw.Text('Software provided by Mellitron Tech',
                  style: n(6), textAlign: pw.TextAlign.center),
              pw.Text('+92 344 2324952',
                  style: n(6), textAlign: pw.TextAlign.center),
              pw.SizedBox(height: 8),
              pw.Text('*** ${sale.invoiceNo} ***',
                  style: n(7), textAlign: pw.TextAlign.center),
            ]);
      },
    ));
    return doc;
  }

  pw.Widget _r(
          String label, String value, pw.TextStyle normal, pw.TextStyle bold) =>
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 1),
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
      final name = 'KataReceipt-${customer.name}.pdf';
      if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
        final dir = await getApplicationDocumentsDirectory();
        await File('${dir.path}/$name').writeAsBytes(bytes);
        Get.snackbar('💾 Saved', 'Documents/$name',
            backgroundColor: const Color(0xFF0D2E1F),
            colorText: const Color(0xFF00C896));
      } else {
        await Printing.sharePdf(bytes: bytes, filename: name);
      }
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
      final name = 'KataStatement-${customer.name}.pdf';
      if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
        final dir = await getApplicationDocumentsDirectory();
        await File('${dir.path}/$name').writeAsBytes(bytes);
        Get.snackbar('💾 Saved', 'Documents/$name',
            backgroundColor: const Color(0xFF0D2E1F),
            colorText: const Color(0xFF00C896));
      } else {
        await Printing.sharePdf(bytes: bytes, filename: name);
      }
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
    const fmt = PdfPageFormat(226, double.infinity, marginAll: 10);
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
                pw.Text(s.businessName,
                    style: b(14), textAlign: pw.TextAlign.center),
                if (s.phone.isNotEmpty)
                  pw.Text('Tel: ${s.phone}',
                      style: n(7), textAlign: pw.TextAlign.center),
                pw.SizedBox(height: 4),
                pw.Divider(thickness: 1),
                pw.SizedBox(height: 4),
                pw.Text('KATA PAYMENT RECEIPT',
                    style: b(11), textAlign: pw.TextAlign.center),
                pw.SizedBox(height: 6),
                _r('Customer:', customer.name, n(9), b(9)),
                _r('Phone:', customer.phone, n(9), b(9)),
                _r('Date:', _fmtDate(payment.createdAt), n(9), b(9)),
                _r('Time:', _fmtTime(payment.createdAt), n(9), b(9)),
                _r('Method:', payment.paymentMethod, n(9), b(9)),
                if (payment.note.isNotEmpty)
                  _r('Note:', payment.note, n(9), b(9)),
                pw.SizedBox(height: 6),
                pw.Divider(thickness: 1),
                pw.SizedBox(height: 4),
                pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text('AMOUNT PAID', style: b(12)),
                      pw.Text('Rs ${payment.amount.toStringAsFixed(0)}',
                          style: b(14)),
                    ]),
                pw.SizedBox(height: 4),
                pw.Container(
                  padding: const pw.EdgeInsets.all(8),
                  decoration: pw.BoxDecoration(
                      border: pw.Border.all(width: 0.5),
                      borderRadius:
                          const pw.BorderRadius.all(pw.Radius.circular(4))),
                  child: pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text('Remaining Kata Balance:', style: n(9)),
                        pw.Text('Rs ${remainingBalance.toStringAsFixed(0)}',
                            style: b(10)),
                      ]),
                ),
                pw.SizedBox(height: 8),
                pw.Divider(thickness: 1),
                pw.SizedBox(height: 6),
                pw.Text('Thank You!',
                    style: b(11), textAlign: pw.TextAlign.center),
                pw.Text('Payment recorded successfully.',
                    style: n(8), textAlign: pw.TextAlign.center),
                pw.SizedBox(height: 8),
                pw.Text(
                    '${_fmtDate(payment.createdAt)} - ${payment.paymentMethod}',
                    style: n(7),
                    textAlign: pw.TextAlign.center),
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
                        pw.Text(s.businessName, style: b(18)),
                        if (s.phone.isNotEmpty) pw.Text(s.phone, style: n(10)),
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
