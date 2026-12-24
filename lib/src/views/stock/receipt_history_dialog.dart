// lib/src/views/stock/receipt_history_dialog.dart
//
// Past stock receipts. "Reprint labels" opens the label dialog with the same
// barcodes the products already have — nothing new is generated.

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:posora/db/receiving_dao.dart';
import 'package:posora/src/models/receiving_models.dart';
import 'package:posora/src/theme/ai_app_theme.dart';
import 'package:posora/src/views/stock/label_batch_dialog.dart';
import 'package:posora/src/views/stock/stock_ui.dart';

Future<void> showReceiptHistoryDialog() =>
    Get.dialog(const _HistoryDialog());

class _HistoryDialog extends StatefulWidget {
  const _HistoryDialog();

  @override
  State<_HistoryDialog> createState() => _HistoryDialogState();
}

class _HistoryDialogState extends State<_HistoryDialog> {
  late Future<List<ReceiptSummary>> _future;
  String? _busyId;

  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];

  @override
  void initState() {
    super.initState();
    _future = ReceivingDao.instance.listReceipts();
  }

  Future<void> _reprint(ReceiptSummary r) async {
    setState(() => _busyId = r.id);
    try {
      final variants = await ReceivingDao.instance.receiptVariants(r.id);
      if (variants.isEmpty) {
        Get.snackbar('Nothing to print', 'This receipt has no products left',
            backgroundColor: C.card, colorText: AppColors.red);
        return;
      }
      await showLabelBatchDialog(
          title: 'Reprint labels — ${r.receiptNo}', variants: variants);
    } catch (e) {
      Get.snackbar('Could not open receipt', e.toString(),
          backgroundColor: C.card, colorText: AppColors.red);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: C.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
            maxWidth: 640,
            maxHeight: MediaQuery.of(context).size.height * 0.85),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              const Icon(Icons.history_rounded,
                  color: AppColors.primary, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Past stock receipts',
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
            Flexible(
              child: FutureBuilder<List<ReceiptSummary>>(
                future: _future,
                builder: (_, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return const Padding(
                        padding: EdgeInsets.all(30),
                        child: CircularProgressIndicator());
                  }
                  final list = snap.data ?? const <ReceiptSummary>[];
                  if (list.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.all(30),
                      child: Text('No receipts yet.',
                          style: TextStyle(color: C.textSub)),
                    );
                  }
                  return ListView.separated(
                    shrinkWrap: true,
                    itemCount: list.length,
                    separatorBuilder: (_, __) =>
                        Divider(height: 1, color: C.cardBorder),
                    itemBuilder: (_, i) {
                      final r = list[i];
                      final d = r.receiveDate;
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Row(children: [
                          Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                      '${r.receiptNo} · ${d.day} ${_months[d.month - 1]} ${d.year}',
                                      style: TextStyle(
                                          color: C.text,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700)),
                                  const SizedBox(height: 2),
                                  Text(
                                      [
                                        if (r.supplierName.isNotEmpty)
                                          r.supplierName,
                                        if (r.invoiceNo.isNotEmpty)
                                          'Inv ${r.invoiceNo}',
                                        '${r.cartons} carton${r.cartons == 1 ? '' : 's'}',
                                        '${r.pairs} pairs',
                                        fmtMoney(r.amount),
                                      ].join(' · '),
                                      style: TextStyle(
                                          color: C.textSub, fontSize: 12)),
                                ]),
                          ),
                          sButton('Reprint labels',
                              _busyId == null ? () => _reprint(r) : null,
                              icon: Icons.print_rounded,
                              busy: _busyId == r.id),
                        ]),
                      );
                    },
                  );
                },
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
