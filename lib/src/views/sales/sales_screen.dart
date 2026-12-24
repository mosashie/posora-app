import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:posora/src/controllers/auth/auth_controller.dart';
import 'package:posora/src/controllers/sales_controller.dart';
import 'package:posora/src/models/user_model.dart';

import 'package:posora/src/models/app_models.dart';
import 'package:posora/src/theme/ai_app_theme.dart';
import 'package:posora/src/utils/recipe_services.dart';

// ═══════════════════════════════════════════════════════════════════════════════
//  SalesScreen — History + Returns + Top Products
// ═══════════════════════════════════════════════════════════════════════════════

class SalesScreen extends StatelessWidget {
  SalesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    Get.find<SalesController>();
    return Container(
      color: C.bg,
      child: LayoutBuilder(builder: (_, c) {
        final wide = c.maxWidth >= 1000;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Left — sales list
            Expanded(
              flex: 3,
              child: Column(children: [
                _Header(),
                _FilterBar(),
                Expanded(child: _SalesList()),
              ]),
            ),
            // Right — summary + top products (wide only)
            if (wide) ...[
              VerticalDivider(color: C.cardBorder, width: 1),
              SizedBox(
                width: 320,
                child: _RightPanel(),
              ),
            ],
          ],
        );
      }),
    );
  }
}

// ─── Header with search + stats ───────────────────────────────────────────────

class _Header extends StatelessWidget {
  _Header();

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<SalesController>();
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
      decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: C.cardBorder))),
      child: Column(children: [
        Row(children: [
          Text('Sales History',
              style: TextStyle(
                  color: C.text, fontSize: 18, fontWeight: FontWeight.w700)),
          const Spacer(),
          // Refresh
          GestureDetector(
            onTap: ctrl.load,
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                  color: C.card,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: C.cardBorder)),
              child: Icon(Icons.refresh_rounded, color: C.textSub, size: 16),
            ),
          ),
        ]),
        const SizedBox(height: 12),
        // Search
        TextField(
          controller: ctrl.searchController,
          onChanged: (v) => ctrl.searchQuery.value = v,
          style: TextStyle(color: C.text, fontSize: 13),
          decoration: InputDecoration(
            hintText: 'Search by invoice, customer or product...',
            hintStyle: TextStyle(color: C.textMuted, fontSize: 13),
            prefixIcon: Icon(Icons.search_rounded, color: C.textSub, size: 16),
            suffixIcon: Obx(() => ctrl.searchQuery.value.isNotEmpty
                ? GestureDetector(
                    onTap: () {
                      ctrl.searchController.clear();
                      ctrl.searchQuery.value = '';
                    },
                    child:
                        Icon(Icons.close_rounded, color: C.textSub, size: 14))
                : const SizedBox.shrink()),
            filled: true,
            fillColor: C.bg,
            contentPadding: const EdgeInsets.symmetric(vertical: 10),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: C.cardBorder)),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: C.cardBorder)),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide:
                    const BorderSide(color: AppColors.primary, width: 1.5)),
          ),
        ),
        const SizedBox(height: 12),
        // KPI row
        Obx(() => Row(children: [
              _kpi('Total', 'Rs ${_fmt(ctrl.totalRevenue)}', AppColors.green),
              const SizedBox(width: 8),
              _kpi('Sales', '${ctrl.totalSalesCount}', AppColors.primary),
              const SizedBox(width: 8),
              _kpi('Cash', 'Rs ${_fmt(ctrl.totalCash)}',
                  const Color(0xFF00C896)),
              const SizedBox(width: 8),
              _kpi('Online', 'Rs ${_fmt(ctrl.totalOnline)}',
                  const Color(0xFF4F6EF7)),
              const SizedBox(width: 8),
              _kpi('Kata', 'Rs ${_fmt(ctrl.totalKata)}', AppColors.orange),
            ])),
      ]),
    );
  }

  Widget _kpi(String label, String value, Color color) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
          decoration: BoxDecoration(
            color: color.withOpacity(0.08),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(children: [
            Text(value,
                style: TextStyle(
                    color: color, fontSize: 13, fontWeight: FontWeight.w800)),
            Text(label, style: TextStyle(color: C.textSub, fontSize: 10)),
          ]),
        ),
      );
}

// ─── Filter bar ───────────────────────────────────────────────────────────────

class _FilterBar extends StatelessWidget {
  _FilterBar();

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<SalesController>();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: C.cardBorder))),
      child: Row(children: [
        // Payment method filter
        Obx(() => SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: ctrl.paymentMethods.map((m) {
                  final sel = ctrl.filterMethod.value == m;
                  return GestureDetector(
                    onTap: () => ctrl.filterMethod.value = m,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 130),
                      margin: const EdgeInsets.only(right: 6),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color:
                            sel ? AppColors.primary.withOpacity(0.15) : C.card,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: sel ? AppColors.primary : C.cardBorder,
                          width: sel ? 1.5 : 1,
                        ),
                      ),
                      child: Text(m,
                          style: TextStyle(
                              color: sel ? AppColors.primary : C.textSub,
                              fontSize: 12,
                              fontWeight:
                                  sel ? FontWeight.w600 : FontWeight.w400)),
                    ),
                  );
                }).toList(),
              ),
            )),
        const Spacer(),
        // Date filter
        Obx(() => GestureDetector(
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: ctrl.selectedDate.value ?? DateTime.now(),
                  firstDate: DateTime(2020),
                  lastDate: DateTime.now(),
                  builder: (_, child) => Theme(
                    data: ThemeData.dark().copyWith(
                        colorScheme:
                            const ColorScheme.dark(primary: AppColors.primary)),
                    child: child!,
                  ),
                );
                if (picked != null) ctrl.selectedDate.value = picked;
              },
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: ctrl.selectedDate.value != null
                      ? AppColors.primary.withOpacity(0.12)
                      : C.card,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: ctrl.selectedDate.value != null
                        ? AppColors.primary
                        : C.cardBorder,
                  ),
                ),
                child: Row(children: [
                  Icon(Icons.calendar_today_rounded,
                      size: 13,
                      color: ctrl.selectedDate.value != null
                          ? AppColors.primary
                          : C.textSub),
                  const SizedBox(width: 5),
                  Text(
                    ctrl.selectedDate.value != null
                        ? _fmtDateShort(ctrl.selectedDate.value!)
                        : 'Date',
                    style: TextStyle(
                        color: ctrl.selectedDate.value != null
                            ? AppColors.primary
                            : C.textSub,
                        fontSize: 12),
                  ),
                  if (ctrl.selectedDate.value != null) ...[
                    const SizedBox(width: 4),
                    GestureDetector(
                      onTap: ctrl.clearDateFilter,
                      child: const Icon(Icons.close_rounded,
                          size: 12, color: AppColors.primary),
                    ),
                  ],
                ]),
              ),
            )),
      ]),
    );
  }
}

// ─── Sales list ───────────────────────────────────────────────────────────────

class _SalesList extends StatelessWidget {
  _SalesList();

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<SalesController>();
    return Obx(() {
      if (ctrl.isLoading.value) {
        return const Center(
            child: CircularProgressIndicator(color: AppColors.primary));
      }
      final list = ctrl.filtered;
      if (list.isEmpty) {
        return Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('🧾', style: TextStyle(fontSize: 40)),
          const SizedBox(height: 10),
          Text('No sales found',
              style: TextStyle(color: C.textSub, fontSize: 14)),
        ]));
      }
      return ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: list.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (_, i) => _SaleCard(sw: list[i]),
      );
    });
  }
}

// ─── Sale card ────────────────────────────────────────────────────────────────

class _SaleCard extends StatelessWidget {
  final SaleWithItems sw;
  _SaleCard({required this.sw});

  static const _methodColors = {
    'Cash': Color(0xFF00C896),
    'Online': Color(0xFF4F6EF7),
    'Kata': Color(0xFFFF8C42),
    'Split': Color(0xFF9B59B6),
  };

  @override
  Widget build(BuildContext context) {
    final sale = sw.sale;
    final isReturn = sale.total < 0;
    final color = isReturn
        ? AppColors.red
        : (_methodColors[sale.paymentMethod] ?? AppColors.primary);

    return GestureDetector(
      onTap: () => _showDetail(context),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isReturn ? AppColors.red.withOpacity(0.05) : C.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: isReturn ? AppColors.red.withOpacity(0.3) : C.cardBorder),
        ),
        child: Row(children: [
          // Icon
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Center(
              child: Text(
                isReturn ? '↩️' : _methodIcon(sale.paymentMethod),
                style: const TextStyle(fontSize: 18),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text(sale.invoiceNo,
                    style: TextStyle(
                        color: C.text,
                        fontSize: 13,
                        fontWeight: FontWeight.w700)),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(isReturn ? 'RETURN' : sale.paymentMethod,
                      style: TextStyle(
                          color: color,
                          fontSize: 9,
                          fontWeight: FontWeight.w700)),
                ),
              ]),
              const SizedBox(height: 3),
              Text(
                '${sw.customer?.name ?? 'Walk-in'}  ·  '
                '${sw.items.length} item${sw.items.length == 1 ? '' : 's'}  ·  '
                '${_fmtDateShort(sale.createdAt)}'
                '${sale.userName.isEmpty ? '' : '  ·  by ${sale.userName}'}',
                style: TextStyle(color: C.textSub, fontSize: 11),
              ),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(
              '${isReturn ? '-' : ''}Rs ${_fmt(sale.total.abs())}',
              style: TextStyle(
                  color: isReturn ? AppColors.red : C.text,
                  fontSize: 14,
                  fontWeight: FontWeight.w800),
            ),
            if (sale.change > 0)
              Text('Change: Rs ${_fmt(sale.change)}',
                  style: TextStyle(color: C.textMuted, fontSize: 10)),
          ]),
        ]),
      ),
    );
  }

  String _methodIcon(String m) {
    switch (m) {
      case 'Cash':
        return '💵';
      case 'Online':
        return '📱';
      case 'Kata':
        return '📒';
      case 'Split':
        return '✂️';
      default:
        return '🧾';
    }
  }

  void _showDetail(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => _SaleDetailDialog(sw: sw),
    );
  }
}

// ─── Sale detail dialog ───────────────────────────────────────────────────────

class _SaleDetailDialog extends StatelessWidget {
  final SaleWithItems sw;
  _SaleDetailDialog({required this.sw});

  @override
  Widget build(BuildContext context) {
    final sale = sw.sale;
    final isReturn = sale.total < 0;

    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        width: 500,
        constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.85),
        decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: C.cardBorder),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          // Header
          Container(
            padding: const EdgeInsets.fromLTRB(20, 18, 16, 16),
            decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: C.cardBorder))),
            child: Row(children: [
              Text(isReturn ? '↩️ Return' : '🧾 Receipt',
                  style: TextStyle(
                      color: C.text,
                      fontSize: 16,
                      fontWeight: FontWeight.w700)),
              const SizedBox(width: 8),
              Text(sale.invoiceNo,
                  style: TextStyle(color: C.textSub, fontSize: 13)),
              const Spacer(),
              // Return button — only for positive sales
              if (!isReturn && AuthController.to.can(Perm.salesReturn))
                GestureDetector(
                  onTap: () {
                    Get.back();
                    _showReturnDialog(context);
                  },
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: AppColors.red.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.red.withOpacity(0.4)),
                    ),
                    child: Row(children: [
                      const Icon(Icons.undo_rounded,
                          color: AppColors.red, size: 14),
                      const SizedBox(width: 5),
                      const Text('Return',
                          style: TextStyle(
                              color: AppColors.red,
                              fontSize: 12,
                              fontWeight: FontWeight.w600)),
                    ]),
                  ),
                ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => Get.back(),
                child: Icon(Icons.close_rounded, color: C.textSub, size: 20),
              ),
            ]),
          ),

          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Customer + date
                    Row(children: [
                      Icon(Icons.person_rounded, color: C.textSub, size: 14),
                      const SizedBox(width: 6),
                      Text(sw.customer?.name ?? 'Walk-in Customer',
                          style: TextStyle(color: C.text, fontSize: 13)),
                      const Spacer(),
                      Text(_fmtDateTime(sale.createdAt),
                          style: TextStyle(color: C.textSub, fontSize: 12)),
                    ]),
                    const SizedBox(height: 14),

                    // Items table
                    Container(
                      decoration: BoxDecoration(
                        color: C.bg,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(children: [
                        // Header
                        Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 8),
                          child: Row(children: [
                            _th('Product', flex: 4),
                            _th('Qty', flex: 1),
                            _th('Price', flex: 2),
                            _th('Subtotal', flex: 2),
                          ]),
                        ),
                        Divider(color: C.cardBorder, height: 1),
                        ...sw.items.map((item) => Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 10),
                              child: Row(children: [
                                Expanded(
                                  flex: 4,
                                  child: Text(item.productName,
                                      style: TextStyle(
                                          color: C.text, fontSize: 12)),
                                ),
                                Expanded(
                                  flex: 1,
                                  child: Text('${item.quantity.abs()}',
                                      style: TextStyle(
                                          color: C.textSub, fontSize: 12)),
                                ),
                                Expanded(
                                  flex: 2,
                                  child: Text('Rs ${_fmt(item.unitPrice)}',
                                      style: TextStyle(
                                          color: C.textSub, fontSize: 12)),
                                ),
                                Expanded(
                                  flex: 2,
                                  child: Text('Rs ${_fmt(item.subtotal.abs())}',
                                      style: TextStyle(
                                          color: C.text,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600)),
                                ),
                              ]),
                            )),
                      ]),
                    ),
                    const SizedBox(height: 14),

                    // Totals
                    _totalRow('Subtotal', 'Rs ${_fmt(sale.subtotal.abs())}',
                        C.textSub),
                    if (sale.discountAmount > 0)
                      _totalRow(
                          'Discount (${sale.discountPct.toStringAsFixed(0)}%)',
                          '- Rs ${_fmt(sale.discountAmount)}',
                          AppColors.green),
                    if (sale.taxAmount > 0)
                      _totalRow('GST (${sale.taxPct.toStringAsFixed(0)}%)',
                          '+ Rs ${_fmt(sale.taxAmount)}', AppColors.orange),
                    Divider(color: C.cardBorder, height: 16),
                    Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('TOTAL',
                              style: TextStyle(
                                  color: C.text,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700)),
                          Text('Rs ${_fmt(sale.total.abs())}',
                              style: TextStyle(
                                  color: isReturn
                                      ? AppColors.red
                                      : AppColors.green,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800)),
                        ]),
                    if (!isReturn && sale.cashReceived > 0) ...[
                      const SizedBox(height: 6),
                      _totalRow('Paid (${sale.paymentMethod})',
                          'Rs ${_fmt(sale.cashReceived)}', AppColors.primary),
                      if (sale.change > 0)
                        _totalRow('Change', 'Rs ${_fmt(sale.change)}',
                            AppColors.green),
                    ],
                    if (sale.note.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                            color: C.bg,
                            borderRadius: BorderRadius.circular(8)),
                        child: Row(children: [
                          Icon(Icons.notes_rounded,
                              size: 13, color: C.textMuted),
                          const SizedBox(width: 6),
                          Expanded(
                              child: Text(sale.note,
                                  style: TextStyle(
                                      color: C.textSub, fontSize: 12))),
                        ]),
                      ),
                    ],
                  ]),
            ),
          ),

          // Footer — print button
          Container(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
            decoration: BoxDecoration(
                border: Border(top: BorderSide(color: C.cardBorder))),
            child: Row(children: [
              Expanded(
                child: GestureDetector(
                  onTap: () => _printReceipt(sale),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    margin: const EdgeInsets.only(right: 8),
                    decoration: BoxDecoration(
                      color: C.bg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: C.cardBorder),
                    ),
                    child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.print_rounded, color: C.textSub, size: 16),
                          SizedBox(width: 6),
                          Text('Print',
                              style: TextStyle(
                                  color: C.textSub,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600)),
                        ]),
                  ),
                ),
              ),
              Expanded(
                child: GestureDetector(
                  onTap: () => _savePdf(sale),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                      border:
                          Border.all(color: AppColors.primary.withOpacity(0.4)),
                    ),
                    child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.picture_as_pdf_rounded,
                              color: AppColors.primary, size: 16),
                          SizedBox(width: 6),
                          Text('Save PDF',
                              style: TextStyle(
                                  color: AppColors.primary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600)),
                        ]),
                  ),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _th(String label, {int flex = 1}) => Expanded(
        flex: flex,
        child: Text(label,
            style: TextStyle(
                color: C.textSub, fontSize: 10, fontWeight: FontWeight.w600)),
      );

  Widget _totalRow(String label, String value, Color vc) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child:
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(label, style: TextStyle(color: C.textSub, fontSize: 12)),
          Text(value,
              style: TextStyle(
                  color: vc, fontSize: 12, fontWeight: FontWeight.w600)),
        ]),
      );

  void _printReceipt(SaleModel sale) {
    ReceiptService.instance.printReceipt(
      sale: sale,
      items: sw.items,
      customer: sw.customer,
    );
  }

  void _savePdf(SaleModel sale) {
    ReceiptService.instance.savePdf(
      sale: sale,
      items: sw.items,
      customer: sw.customer,
    );
  }

  void _showReturnDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => _ReturnDialog(sw: sw),
    );
  }
}

// ─── Return dialog ────────────────────────────────────────────────────────────

class _ReturnDialog extends StatefulWidget {
  final SaleWithItems sw;
  const _ReturnDialog({required this.sw});
  @override
  State<_ReturnDialog> createState() => _ReturnDialogState();
}

class _ReturnDialogState extends State<_ReturnDialog> {
  final ctrl = Get.find<SalesController>();
  final reasonCtrl = TextEditingController();
  String _method = 'Cash';
  final Map<String, int> _returnQty = {};

  @override
  void initState() {
    super.initState();
    for (final item in widget.sw.items) {
      _returnQty[item.productId] = 0;
    }
  }

  @override
  void dispose() {
    reasonCtrl.dispose();
    super.dispose();
  }

  double get _refundTotal {
    double total = 0;
    for (final item in widget.sw.items) {
      final qty = _returnQty[item.productId] ?? 0;
      total += item.unitPrice * qty;
    }
    if (widget.sw.sale.discountPct > 0) {
      total *= (1 - widget.sw.sale.discountPct / 100);
    }
    return total;
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        width: 460,
        decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: C.cardBorder),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          // Header
          Container(
            padding: const EdgeInsets.fromLTRB(20, 18, 16, 16),
            decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: C.cardBorder))),
            child: Row(children: [
              const Icon(Icons.undo_rounded, color: AppColors.red, size: 18),
              const SizedBox(width: 8),
              Text('Return — ${widget.sw.sale.invoiceNo}',
                  style: TextStyle(
                      color: C.text,
                      fontSize: 15,
                      fontWeight: FontWeight.w700)),
              const Spacer(),
              GestureDetector(
                  onTap: () => Get.back(),
                  child: Icon(Icons.close_rounded, color: C.textSub, size: 20)),
            ]),
          ),

          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Select items to return:',
                        style: TextStyle(
                            color: C.textSub,
                            fontSize: 11,
                            fontWeight: FontWeight.w600)),
                    const SizedBox(height: 10),

                    // Item rows
                    ...widget.sw.items.map((item) {
                      final qty = _returnQty[item.productId] ?? 0;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color:
                              qty > 0 ? AppColors.red.withOpacity(0.06) : C.bg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: qty > 0
                                ? AppColors.red.withOpacity(0.3)
                                : C.cardBorder,
                          ),
                        ),
                        child: Row(children: [
                          Expanded(
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                Text(item.productName,
                                    style: TextStyle(
                                        color: C.text,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500)),
                                Text(
                                    'Sold: ${item.quantity} × Rs ${_fmt(item.unitPrice)}',
                                    style: TextStyle(
                                        color: C.textSub, fontSize: 11)),
                              ])),
                          // Qty stepper
                          Row(children: [
                            _stepBtn(Icons.remove_rounded, () {
                              if (qty > 0)
                                setState(
                                    () => _returnQty[item.productId] = qty - 1);
                            }),
                            SizedBox(
                              width: 36,
                              child: Text('$qty',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                      color: qty > 0 ? AppColors.red : C.text,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700)),
                            ),
                            _stepBtn(Icons.add_rounded, () {
                              if (qty < item.quantity)
                                setState(
                                    () => _returnQty[item.productId] = qty + 1);
                            }),
                          ]),
                        ]),
                      );
                    }),
                    const SizedBox(height: 14),

                    // Reason
                    Text('Reason',
                        style: TextStyle(
                            color: C.textSub,
                            fontSize: 11,
                            fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: reasonCtrl,
                      style: TextStyle(color: C.text, fontSize: 13),
                      decoration: InputDecoration(
                        hintText:
                            'e.g. Damaged, Wrong item, Customer changed mind...',
                        hintStyle: TextStyle(color: C.textMuted, fontSize: 12),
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
                    const SizedBox(height: 12),

                    // Refund method
                    Text('Refund Method',
                        style: TextStyle(
                            color: C.textSub,
                            fontSize: 11,
                            fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    Row(children: [
                      for (final m in ['Cash', 'Online', 'Store Credit'])
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() => _method = m),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 130),
                              margin: const EdgeInsets.only(right: 6),
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              decoration: BoxDecoration(
                                color: _method == m
                                    ? AppColors.red.withOpacity(0.12)
                                    : C.bg,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: _method == m
                                      ? AppColors.red
                                      : C.cardBorder,
                                  width: _method == m ? 1.5 : 1,
                                ),
                              ),
                              child: Text(m,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                      color: _method == m
                                          ? AppColors.red
                                          : C.textSub,
                                      fontSize: 11,
                                      fontWeight: _method == m
                                          ? FontWeight.w600
                                          : FontWeight.w400)),
                            ),
                          ),
                        ),
                    ]),
                    const SizedBox(height: 16),

                    // Refund total preview
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: _refundTotal > 0
                            ? AppColors.red.withOpacity(0.08)
                            : C.bg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: _refundTotal > 0
                              ? AppColors.red.withOpacity(0.3)
                              : C.cardBorder,
                        ),
                      ),
                      child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Refund Amount',
                                style:
                                    TextStyle(color: C.textSub, fontSize: 13)),
                            Text('Rs ${_fmt(_refundTotal)}',
                                style: TextStyle(
                                    color: _refundTotal > 0
                                        ? AppColors.red
                                        : C.textMuted,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800)),
                          ]),
                    ),
                  ]),
            ),
          ),

          // Confirm
          Container(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
            decoration: BoxDecoration(
                border: Border(top: BorderSide(color: C.cardBorder))),
            child: GestureDetector(
              onTap: _refundTotal > 0 ? _confirm : null,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 13),
                decoration: BoxDecoration(
                  color: _refundTotal > 0 ? AppColors.red : C.card,
                  borderRadius: BorderRadius.circular(10),
                ),
                child:
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(Icons.undo_rounded,
                      color: _refundTotal > 0 ? Colors.white : C.textMuted,
                      size: 18),
                  const SizedBox(width: 8),
                  Text(
                    _refundTotal > 0
                        ? 'Process Return — Rs ${_fmt(_refundTotal)}'
                        : 'Select items to return',
                    style: TextStyle(
                        color: _refundTotal > 0 ? Colors.white : C.textMuted,
                        fontSize: 14,
                        fontWeight: FontWeight.w700),
                  ),
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _stepBtn(IconData icon, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
              color: C.card,
              borderRadius: BorderRadius.circular(7),
              border: Border.all(color: C.cardBorder)),
          child: Icon(icon, size: 14, color: C.textSub),
        ),
      );

  void _confirm() {
    final hasItems = _returnQty.values.any((q) => q > 0);
    if (!hasItems) return;
    ctrl.processReturn(
      saleWithItems: widget.sw,
      returnItems: Map.from(_returnQty),
      reason: reasonCtrl.text.trim().isEmpty
          ? 'No reason given'
          : reasonCtrl.text.trim(),
      refundMethod: _method,
    );
    Get.back();
  }
}

// ─── Right panel — summary + top products ─────────────────────────────────────

class _RightPanel extends StatelessWidget {
  _RightPanel();

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<SalesController>();
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(children: [
        // Top selling products
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: C.card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: C.cardBorder),
          ),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Top Selling Products',
                style: TextStyle(
                    color: C.text, fontSize: 14, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text('Based on current filter',
                style: TextStyle(color: C.textSub, fontSize: 11)),
            const SizedBox(height: 14),
            Divider(color: C.cardBorder, height: 1),
            const SizedBox(height: 8),
            Obx(() {
              final products = ctrl.topProducts;
              if (products.isEmpty) {
                return Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(
                      child: Text('No data',
                          style: TextStyle(color: C.textSub, fontSize: 13))),
                );
              }
              final maxRev = (products.first['revenue'] as double);
              return Column(
                children: products.asMap().entries.map((e) {
                  final idx = e.key;
                  final prod = e.value;
                  final rev = prod['revenue'] as double;
                  final qty = prod['qty'] as double;
                  final frac = maxRev > 0 ? rev / maxRev : 0.0;
                  final rankColors = [
                    AppColors.orange,
                    C.textSub,
                    const Color(0xFF8B6914),
                  ];
                  final rc = idx < 3 ? rankColors[idx] : C.textMuted;

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            SizedBox(
                              width: 24,
                              child: Text('#${idx + 1}',
                                  style: TextStyle(
                                      color: rc,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700)),
                            ),
                            Expanded(
                              child: Text(prod['name'] as String,
                                  style: TextStyle(
                                      color: C.text,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500),
                                  overflow: TextOverflow.ellipsis),
                            ),
                            Text('Rs ${_fmt(rev)}',
                                style: TextStyle(
                                    color: C.text,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600)),
                          ]),
                          const SizedBox(height: 4),
                          Row(children: [
                            const SizedBox(width: 24),
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(3),
                                child: LinearProgressIndicator(
                                  value: frac,
                                  minHeight: 4,
                                  backgroundColor: C.cardBorder,
                                  valueColor: AlwaysStoppedAnimation(
                                      AppColors.primary.withOpacity(0.7)),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text('$qty sold',
                                style: TextStyle(
                                    color: C.textMuted, fontSize: 10)),
                          ]),
                        ]),
                  );
                }).toList(),
              );
            }),
          ]),
        ),
      ]),
    );
  }
}

// ─── Helpers ──────────────────────────────────────────────────────────────────

String _fmt(double v) {
  if (v >= 1000)
    return '${v ~/ 1000},${(v % 1000).toStringAsFixed(0).padLeft(3, '0')}';
  return v.toStringAsFixed(0);
}

String _fmtDateShort(DateTime d) => '${d.day}/${d.month}/${d.year}';

String _fmtDateTime(DateTime d) {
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
  final h = d.hour.toString().padLeft(2, '0');
  final min = d.minute.toString().padLeft(2, '0');
  return '${d.day} ${m[d.month - 1]} ${d.year}  $h:$min';
}
