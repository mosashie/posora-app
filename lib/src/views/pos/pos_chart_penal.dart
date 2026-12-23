import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:posora/src/theme/ai_app_theme.dart';

import '../../controllers/pos_controller.dart';

class PosCartPanel extends StatelessWidget {
  PosCartPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<PosController>();

    return Container(
      decoration: BoxDecoration(
        color: C.sidebar,
        border: Border(left: BorderSide(color: C.cardBorder, width: 1)),
      ),
      child: Column(
        children: [
          // Cart header
          _CartHeader(),
          // Customer selector
          _CustomerSelector(),
          Divider(color: C.cardBorder, height: 1),
          // Cart items
          Expanded(child: _CartItemsList()),
          Divider(color: C.cardBorder, height: 1),
          // Totals
          _CartTotals(),
          // Checkout button
          _CheckoutBar(),
        ],
      ),
    );
  }
}

// ─── Header ───────────────────────────────────────────────────────────────────

class _CartHeader extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<PosController>();
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
      child: Row(
        children: [
          const Icon(Icons.shopping_cart_rounded,
              color: AppColors.primary, size: 18),
          const SizedBox(width: 8),
          Obx(() => Text(
                'Cart  (${ctrl.totalItems} items)',
                style: TextStyle(
                  color: C.text,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              )),
          const Spacer(),
          // Held orders badge
          Obx(() => ctrl.heldOrders.isNotEmpty
              ? GestureDetector(
                  onTap: () => _showHeldOrders(context, ctrl),
                  child: Container(
                    margin: const EdgeInsets.only(right: 8),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.orange.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(6),
                      border:
                          Border.all(color: AppColors.orange.withOpacity(0.4)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.pause_rounded,
                            size: 12, color: AppColors.orange),
                        const SizedBox(width: 4),
                        Text('${ctrl.heldOrders.length} Held',
                            style: TextStyle(
                                color: AppColors.orange,
                                fontSize: 11,
                                fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                )
              : const SizedBox.shrink()),
          // Clear
          Obx(() => ctrl.cart.isEmpty
              ? const SizedBox.shrink()
              : GestureDetector(
                  onTap: ctrl.clearCart,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.red.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text('Clear',
                        style: TextStyle(
                            color: AppColors.red,
                            fontSize: 11,
                            fontWeight: FontWeight.w600)),
                  ),
                )),
        ],
      ),
    );
  }

  void _showHeldOrders(BuildContext context, PosController ctrl) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: C.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Text('Held Orders',
            style: TextStyle(color: C.text)),
        content: SizedBox(
          width: 320,
          child: Obx(() => Column(
                mainAxisSize: MainAxisSize.min,
                children: ctrl.heldOrders.asMap().entries.map((e) {
                  final idx = e.key;
                  final order = e.value;
                  final total = order.fold<double>(0, (s, i) => s + i.subtotal);
                  return ListTile(
                    leading: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AppColors.orange.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Center(
                          child: Text('${idx + 1}',
                              style: TextStyle(
                                  color: AppColors.orange,
                                  fontWeight: FontWeight.w700))),
                    ),
                    title: Text('Sale #${idx + 1} — ${order.length} items',
                        style: TextStyle(
                            color: C.text, fontSize: 13)),
                    subtitle: Text('Rs ${total.toStringAsFixed(0)}',
                        style: TextStyle(
                            color: C.textSub, fontSize: 12)),
                    trailing: ElevatedButton(
                      onPressed: () {
                        ctrl.recallHeld(idx);
                        Get.back();
                      },
                      style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary),
                      child:
                          const Text('Recall', style: TextStyle(fontSize: 12)),
                    ),
                  );
                }).toList(),
              )),
        ),
      ),
    );
  }
}

// ─── Customer Selector ────────────────────────────────────────────────────────

class _CustomerSelector extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<PosController>();
    return Obx(() {
      final cust = ctrl.selectedCustomer.value;
      return GestureDetector(
        onTap: () => ctrl.showCustomerModal.value = true,
        child: Container(
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: cust != null
                ? AppColors.primary.withOpacity(0.08)
                : C.card,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: cust != null
                  ? AppColors.primary.withOpacity(0.4)
                  : C.cardBorder,
            ),
          ),
          child: Row(
            children: [
              Icon(
                cust != null ? Icons.person_rounded : Icons.person_add_rounded,
                size: 15,
                color:
                    cust != null ? AppColors.primary : C.textSub,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  cust != null ? cust.name : 'Select Customer',
                  style: TextStyle(
                    color: cust != null
                        ? C.text
                        : C.textSub,
                    fontSize: 13,
                    fontWeight:
                        cust != null ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ),
              if (cust != null && cust.kataBalance > 0)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.orange.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text('Kata: Rs ${cust.kataBalance.toStringAsFixed(0)}',
                      style: TextStyle(
                          color: AppColors.orange,
                          fontSize: 10,
                          fontWeight: FontWeight.w600)),
                ),
              if (cust != null)
                GestureDetector(
                  onTap: () => ctrl.selectedCustomer.value = null,
                  child: Padding(
                    padding: EdgeInsets.only(left: 6),
                    child: Icon(Icons.close_rounded,
                        size: 14, color: C.textSub),
                  ),
                ),
              if (cust == null)
                Icon(Icons.chevron_right_rounded,
                    size: 16, color: C.textSub),
            ],
          ),
        ),
      );
    });
  }
}

// ─── Cart Items ───────────────────────────────────────────────────────────────

class _CartItemsList extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<PosController>();
    return Obx(() {
      if (ctrl.cart.isEmpty) {
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('🛒', style: TextStyle(fontSize: 40)),
              const SizedBox(height: 12),
              Text('Cart is empty',
                  style:
                      TextStyle(color: C.textSub, fontSize: 13)),
              const SizedBox(height: 4),
              Text('Tap products to add',
                  style: TextStyle(color: C.textMuted, fontSize: 11)),
            ],
          ),
        );
      }
      return ListView.separated(
        padding: const EdgeInsets.symmetric(vertical: 8),
        itemCount: ctrl.cart.length,
        separatorBuilder: (_, __) =>
            Divider(color: C.cardBorder.withOpacity(0.5), height: 1),
        itemBuilder: (_, i) => _CartItemRow(item: ctrl.cart[i]),
      );
    });
  }
}

class _CartItemRow extends StatelessWidget {
  final CartItem item;
  _CartItemRow({required this.item});

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<PosController>();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      child: Row(
        children: [
          // Emoji
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: C.card,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Center(
                child: Text(item.product.emoji,
                    style: const TextStyle(fontSize: 18))),
          ),
          const SizedBox(width: 10),
          // Name + price
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.product.name,
                    style: TextStyle(
                        color: C.text,
                        fontSize: 12,
                        fontWeight: FontWeight.w500),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(
                    'Rs ${item.product.price.toStringAsFixed(0)} × ${item.quantity}',
                    style: TextStyle(
                        color: C.textSub, fontSize: 11)),
              ],
            ),
          ),
          // Qty controls
          Row(
            children: [
              _qtyBtn(Icons.remove_rounded,
                  () => ctrl.decrementQty(item.product.id), AppColors.red),
              Container(
                width: 28,
                alignment: Alignment.center,
                child: Text('${item.quantity}',
                    style: TextStyle(
                        color: C.text,
                        fontSize: 13,
                        fontWeight: FontWeight.w700)),
              ),
              _qtyBtn(Icons.add_rounded,
                  () => ctrl.incrementQty(item.product.id), AppColors.green),
            ],
          ),
          const SizedBox(width: 8),
          // Subtotal
          SizedBox(
            width: 64,
            child: Text(
              'Rs ${item.subtotal.toStringAsFixed(0)}',
              textAlign: TextAlign.right,
              style: TextStyle(
                  color: C.text,
                  fontSize: 12,
                  fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _qtyBtn(IconData icon, VoidCallback onTap, Color color) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Icon(icon, size: 14, color: color),
      ),
    );
  }
}

// ─── Totals ───────────────────────────────────────────────────────────────────

class _CartTotals extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<PosController>();
    return Obx(() => Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
          child: Column(
            children: [
              _totalRow('Subtotal', 'Rs ${ctrl.subtotal.toStringAsFixed(0)}',
                  C.textSub),
              if (ctrl.globalDiscount.value > 0)
                _totalRow(
                  'Discount (${ctrl.globalDiscount.value.toStringAsFixed(0)}%)',
                  '- Rs ${ctrl.discountAmount.toStringAsFixed(0)}',
                  AppColors.green,
                ),
              if (ctrl.taxRate.value > 0)
                _totalRow(
                  'Tax (${ctrl.taxRate.value.toStringAsFixed(0)}%)',
                  '+ Rs ${ctrl.taxAmount.toStringAsFixed(0)}',
                  AppColors.orange,
                ),
              Divider(color: C.cardBorder, height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('TOTAL',
                      style: TextStyle(
                          color: C.text,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.5)),
                  Text(
                    'Rs ${ctrl.total.toStringAsFixed(0)}',
                    style: const TextStyle(
                        color: AppColors.green,
                        fontSize: 20,
                        fontWeight: FontWeight.w800),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // Discount + Tax quick actions
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => ctrl.openNumpad(
                          'discount', ctrl.globalDiscount.value),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        decoration: BoxDecoration(
                          color: C.card,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: C.cardBorder),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.local_offer_rounded,
                                size: 13, color: C.textSub),
                            const SizedBox(width: 5),
                            Text(
                              ctrl.globalDiscount.value > 0
                                  ? 'Disc: ${ctrl.globalDiscount.value.toStringAsFixed(0)}%'
                                  : 'Add Discount',
                              style: TextStyle(
                                  color: C.textSub, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        // Toggle tax
                        ctrl.taxRate.value = ctrl.taxRate.value > 0 ? 0 : 17;
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        decoration: BoxDecoration(
                          color: ctrl.taxRate.value > 0
                              ? AppColors.orange.withOpacity(0.1)
                              : C.card,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: ctrl.taxRate.value > 0
                                ? AppColors.orange.withOpacity(0.4)
                                : C.cardBorder,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.receipt_rounded,
                                size: 13, color: C.textSub),
                            const SizedBox(width: 5),
                            Text(
                              ctrl.taxRate.value > 0 ? 'GST: 17%' : 'Add GST',
                              style: TextStyle(
                                  color: C.textSub, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ));
  }

  Widget _totalRow(String label, String value, Color valueColor) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: TextStyle(
                  color: C.textSub, fontSize: 12)),
          Text(value,
              style: TextStyle(
                  color: valueColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }
}

// ─── Checkout Bar ─────────────────────────────────────────────────────────────

class _CheckoutBar extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<PosController>();
    return Obx(() => Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 14),
          child: Column(
            children: [
              Row(
                children: [
                  // Hold sale
                  GestureDetector(
                    onTap: ctrl.holdOrder,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 11),
                      decoration: BoxDecoration(
                        color: C.card,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: C.cardBorder),
                      ),
                      child: Icon(Icons.pause_circle_outline_rounded,
                          color: AppColors.orange, size: 20),
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Checkout
                  Expanded(
                    child: GestureDetector(
                      onTap: ctrl.cart.isEmpty
                          ? null
                          : () => ctrl.showPaymentModal.value = true,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        decoration: BoxDecoration(
                          color: ctrl.cart.isEmpty
                              ? C.card
                              : AppColors.primary,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.payment_rounded,
                                size: 18,
                                color: ctrl.cart.isEmpty
                                    ? C.textMuted
                                    : Colors.white),
                            const SizedBox(width: 8),
                            Text(
                              ctrl.cart.isEmpty
                                  ? 'Add items to checkout'
                                  : 'Charge  Rs ${ctrl.total.toStringAsFixed(0)}',
                              style: TextStyle(
                                color: ctrl.cart.isEmpty
                                    ? C.textMuted
                                    : Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ));
  }
}
