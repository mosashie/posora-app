import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:posora/src/theme/ai_app_theme.dart';
import '../controllers/pos_controller.dart';

// ─── Payment Modal ─────────────────────────────────────────────────────────────

class PaymentModal extends StatelessWidget {
  PaymentModal({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<PosController>();

    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        width: 440,
        decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: C.cardBorder),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Container(
              padding: const EdgeInsets.fromLTRB(20, 18, 16, 18),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: C.cardBorder)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.payment_rounded,
                      color: AppColors.primary, size: 20),
                  const SizedBox(width: 10),
                  Text('Payment',
                      style: TextStyle(
                          color: C.text,
                          fontSize: 16,
                          fontWeight: FontWeight.w700)),
                  const Spacer(),
                  GestureDetector(
                    onTap: () => ctrl.showPaymentModal.value = false,
                    child: Icon(Icons.close_rounded,
                        color: C.textSub, size: 20),
                  ),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(20),
              child: Obx(() => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Amount due
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: C.bg,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Amount Due',
                                style: TextStyle(
                                    color: C.textSub,
                                    fontSize: 13)),
                            Text('Rs ${ctrl.total.toStringAsFixed(0)}',
                                style: TextStyle(
                                    color: C.text,
                                    fontSize: 22,
                                    fontWeight: FontWeight.w800)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Payment method tabs
                      Text('Payment Method',
                          style: TextStyle(
                              color: C.textSub,
                              fontSize: 11,
                              fontWeight: FontWeight.w600)),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          'Cash',
                          'Card',
                          'EasyPaisa',
                          'JazzCash',
                          'Kata'
                        ].map((method) {
                          final isSelected = ctrl.checkoutType.value == method;
                          return Expanded(
                            child: GestureDetector(
                              onTap: () => ctrl.checkoutType.value =
                                  method as CheckoutType,
                              child: Container(
                                margin: const EdgeInsets.only(right: 6),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 9),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? AppColors.primary.withOpacity(0.15)
                                      : C.bg,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: isSelected
                                        ? AppColors.primary
                                        : C.cardBorder,
                                    width: isSelected ? 1.5 : 1,
                                  ),
                                ),
                                child: Column(
                                  children: [
                                    Text(_methodEmoji(method),
                                        style: const TextStyle(fontSize: 16)),
                                    const SizedBox(height: 3),
                                    Text(method,
                                        style: TextStyle(
                                          color: isSelected
                                              ? AppColors.primary
                                              : C.textSub,
                                          fontSize: 10,
                                          fontWeight: isSelected
                                              ? FontWeight.w600
                                              : FontWeight.w400,
                                        ),
                                        textAlign: TextAlign.center),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 16),

                      // Cash received (only for Cash)
                      if (ctrl.checkoutType.value == 'Cash') ...[
                        Text('Cash Received',
                            style: TextStyle(
                                color: C.textSub,
                                fontSize: 11,
                                fontWeight: FontWeight.w600)),
                        const SizedBox(height: 8),
                        GestureDetector(
                          onTap: () =>
                              ctrl.openNumpad('cash', ctrl.cashReceived.value),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 12),
                            decoration: BoxDecoration(
                              color: C.bg,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                  color: AppColors.primary.withOpacity(0.4)),
                            ),
                            child: Row(
                              children: [
                                Text(
                                  ctrl.cashReceived.value > 0
                                      ? 'Rs ${ctrl.cashReceived.value.toStringAsFixed(0)}'
                                      : 'Tap to enter amount',
                                  style: TextStyle(
                                    color: ctrl.cashReceived.value > 0
                                        ? C.text
                                        : C.textMuted,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const Spacer(),
                                const Icon(Icons.dialpad_rounded,
                                    color: AppColors.primary, size: 18),
                              ],
                            ),
                          ),
                        ),
                        // Quick amounts
                        const SizedBox(height: 8),
                        Row(
                          children: _quickAmounts(ctrl.total).map((amt) {
                            return Expanded(
                              child: GestureDetector(
                                onTap: () {
                                  ctrl.cashReceived.value = amt;
                                  ctrl.numpadValue.value =
                                      amt.toStringAsFixed(0);
                                },
                                child: Container(
                                  margin: const EdgeInsets.only(right: 6),
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 7),
                                  decoration: BoxDecoration(
                                    color: C.bg,
                                    borderRadius: BorderRadius.circular(6),
                                    border:
                                        Border.all(color: C.cardBorder),
                                  ),
                                  child: Text('Rs ${amt.toStringAsFixed(0)}',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                          color: C.textSub,
                                          fontSize: 11)),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 12),
                        // Change
                        if (ctrl.cashReceived.value > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 10),
                            decoration: BoxDecoration(
                              color: ctrl.change >= 0
                                  ? AppColors.green.withOpacity(0.08)
                                  : AppColors.red.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: ctrl.change >= 0
                                    ? AppColors.green.withOpacity(0.3)
                                    : AppColors.red.withOpacity(0.3),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  ctrl.change >= 0
                                      ? 'Change to Return'
                                      : 'Amount Short',
                                  style: TextStyle(
                                    color: ctrl.change >= 0
                                        ? AppColors.green
                                        : AppColors.red,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  'Rs ${ctrl.change.abs().toStringAsFixed(0)}',
                                  style: TextStyle(
                                    color: ctrl.change >= 0
                                        ? AppColors.green
                                        : AppColors.red,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],

                      const SizedBox(height: 16),

                      // Complete Sale button
                      GestureDetector(
                        onTap: _canComplete(ctrl) ? ctrl.completeSale : null,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          decoration: BoxDecoration(
                            color: _canComplete(ctrl)
                                ? AppColors.green
                                : C.card,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.check_circle_rounded,
                                  color: _canComplete(ctrl)
                                      ? Colors.white
                                      : C.textMuted,
                                  size: 18),
                              const SizedBox(width: 8),
                              Text(
                                'Complete Sale',
                                style: TextStyle(
                                  color: _canComplete(ctrl)
                                      ? Colors.white
                                      : C.textMuted,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  )),
            ),
          ],
        ),
      ),
    );
  }

  String _methodEmoji(String method) {
    switch (method) {
      case 'Cash':
        return '💵';
      case 'Card':
        return '💳';
      case 'EasyPaisa':
        return '📱';
      case 'JazzCash':
        return '🟠';
      case 'Kata':
        return '📒';
      default:
        return '💰';
    }
  }

  List<double> _quickAmounts(double total) {
    final rounded = (total / 100).ceil() * 100.0;
    return [total, rounded, rounded + 100, rounded + 500];
  }

  bool _canComplete(PosController ctrl) {
    if (ctrl.checkoutType.value == 'Cash') {
      return ctrl.cashReceived.value >= ctrl.total;
    }
    return true;
  }
}

// ─── Numpad Overlay ────────────────────────────────────────────────────────────

class NumpadOverlay extends StatelessWidget {
  NumpadOverlay({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<PosController>();
    final keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '.', '0', '⌫'];

    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        width: 280,
        decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: C.cardBorder),
        ),
        child: Obx(() => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Display
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
                  decoration: BoxDecoration(
                    border:
                        Border(bottom: BorderSide(color: C.cardBorder)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ctrl.numpadTarget.value == 'cash'
                            ? 'Cash Received'
                            : 'Discount %',
                        style: TextStyle(
                            color: C.textSub, fontSize: 11),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        ctrl.numpadValue.value.isEmpty
                            ? '0'
                            : ctrl.numpadValue.value,
                        style: TextStyle(
                            color: C.text,
                            fontSize: 32,
                            fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
                // Grid
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                      childAspectRatio: 1.6,
                    ),
                    itemCount: keys.length,
                    itemBuilder: (_, i) {
                      final key = keys[i];
                      final isDelete = key == '⌫';
                      return GestureDetector(
                        onTap: () => ctrl.appendNumpad(key),
                        child: Container(
                          decoration: BoxDecoration(
                            color: isDelete
                                ? AppColors.red.withOpacity(0.1)
                                : C.bg,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: C.cardBorder),
                          ),
                          child: Center(
                            child: Text(
                              key,
                              style: TextStyle(
                                color: isDelete
                                    ? AppColors.red
                                    : C.text,
                                fontSize: isDelete ? 18 : 20,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                // Done button
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
                  child: GestureDetector(
                    onTap: () => ctrl.showNumpad.value = false,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text('Done',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w700)),
                    ),
                  ),
                ),
              ],
            )),
      ),
    );
  }
}

// ─── Customer Modal ────────────────────────────────────────────────────────────

class CustomerModal extends StatelessWidget {
  CustomerModal({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<PosController>();
    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        width: 380,
        constraints: const BoxConstraints(maxHeight: 500),
        decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: C.cardBorder),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 14, 14),
              child: Row(
                children: [
                  const Icon(Icons.people_rounded,
                      color: AppColors.primary, size: 18),
                  const SizedBox(width: 8),
                  Text('Select Customer',
                      style: TextStyle(
                          color: C.text,
                          fontSize: 15,
                          fontWeight: FontWeight.w700)),
                  const Spacer(),
                  GestureDetector(
                    onTap: () => ctrl.showCustomerModal.value = false,
                    child: Icon(Icons.close_rounded,
                        color: C.textSub, size: 18),
                  ),
                ],
              ),
            ),
            // Search
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
              child: TextField(
                controller: ctrl.customerSearchController,
                onChanged: (v) => ctrl.customerSearch.value = v,
                style:
                    TextStyle(color: C.text, fontSize: 13),
                decoration: InputDecoration(
                  hintText: 'Search by name or phone...',
                  hintStyle:
                      TextStyle(color: C.textMuted, fontSize: 13),
                  prefixIcon: Icon(Icons.search_rounded,
                      color: C.textSub, size: 16),
                  filled: true,
                  fillColor: C.bg,
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide:
                          BorderSide(color: C.cardBorder)),
                  enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide:
                          BorderSide(color: C.cardBorder)),
                  focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: AppColors.primary)),
                ),
              ),
            ),
            Divider(color: C.cardBorder, height: 1),
            // List
            Flexible(
              child: Obx(() => ListView.separated(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    itemCount: ctrl.filteredCustomers.length,
                    separatorBuilder: (_, __) =>
                        Divider(color: C.cardBorder, height: 1),
                    itemBuilder: (_, i) {
                      final c = ctrl.filteredCustomers[i];
                      final isSelected =
                          ctrl.selectedCustomer.value?.id == c.id;
                      return GestureDetector(
                        onTap: () {
                          ctrl.selectedCustomer.value = c;
                          ctrl.showCustomerModal.value = false;
                          ctrl.customerSearch.value = '';
                          ctrl.customerSearchController.clear();
                        },
                        child: Container(
                          color: isSelected
                              ? AppColors.primary.withOpacity(0.08)
                              : Colors.transparent,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 11),
                          child: Row(
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: AppColors.primary.withOpacity(0.1),
                                  shape: BoxShape.circle,
                                ),
                                child: Center(
                                  child: Text(c.name[0],
                                      style: const TextStyle(
                                          color: AppColors.primary,
                                          fontWeight: FontWeight.w700)),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(c.name,
                                        style: TextStyle(
                                            color: C.text,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w500)),
                                    if (c.phone.isNotEmpty)
                                      Text(c.phone,
                                          style: TextStyle(
                                              color: C.textSub,
                                              fontSize: 11)),
                                  ],
                                ),
                              ),
                              if (c.kataBalance > 0)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 7, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: AppColors.orange.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                      'Kata Rs ${c.kataBalance.toStringAsFixed(0)}',
                                      style: const TextStyle(
                                          color: AppColors.orange,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w600)),
                                ),
                              if (isSelected)
                                const Padding(
                                  padding: EdgeInsets.only(left: 8),
                                  child: Icon(Icons.check_circle_rounded,
                                      color: AppColors.primary, size: 18),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  )),
            ),
          ],
        ),
      ),
    );
  }
}
