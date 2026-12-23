import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:posora/src/controllers/dashboard_controller.dart';
import 'package:posora/src/theme/ai_app_theme.dart';

class ShellTopHeader extends StatelessWidget {
  ShellTopHeader({super.key});

  static const _titles = <int, (String, String)>{
    0: ('Dashboard', 'Tuesday, April 28, 2026  ·  PKR Currency'),
    1: ('Point of Sale', 'Active session  ·  PKR Currency'),
    2: ('Products', 'Manage inventory & categories'),
    3: ('Customers', 'Customer list & credit (kata)'),
    4: ('Kata (Credit)', 'Outstanding credit balances'),
    5: ('Expenses', 'Track & manage costs'),
    6: ('Reports', 'Sales, profit & analytics'),
    7: ('Settings', 'App preferences & configuration'),
  };

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<DashboardController>();

    return Obx(() {
      final index = ctrl.selectedNavIndex.value;
      final info = _titles[index] ?? ('Dashboard', '');

      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
        decoration: BoxDecoration(
          color: C.bg,
          border: Border(
            bottom: BorderSide(color: C.cardBorder, width: 1),
          ),
        ),
        child: Row(
          children: [
            // ── Title block ─────────────────────────────────────────────
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 160),
                  child: Text(
                    info.$1,
                    key: ValueKey(info.$1),
                    style: TextStyle(
                      color: C.text,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  info.$2,
                  style:
                      TextStyle(color: C.textSub, fontSize: 12),
                ),
              ],
            ),
            const Spacer(),

            // ── Actions (change per screen) ──────────────────────────────
            _HeaderActions(index: index),
          ],
        ),
      );
    });
  }
}

// ─── Per-screen action buttons ────────────────────────────────────────────────

class _HeaderActions extends StatelessWidget {
  final int index;
  _HeaderActions({required this.index});

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<DashboardController>();

    switch (index) {
      // Dashboard
      case 0:
        return Row(children: [
          _btn('+ New Sale', filled: false, onTap: () => ctrl.setNavIndex(1)),
          const SizedBox(width: 10),
          _btn('Open POS →', filled: true, onTap: () => ctrl.setNavIndex(1)),
        ]);

      // POS
      case 1:
        return Row(children: [
          _badge('Sales Today', 'Rs 47,200', AppColors.green),
          const SizedBox(width: 10),
          _badge('Transactions', '24', AppColors.primary),
          const SizedBox(width: 10),
          _btn('Close POS',
              filled: false, danger: true, onTap: () => ctrl.setNavIndex(0)),
        ]);

      // Products
      case 2:
        return _btn('+ Add Product', filled: true, onTap: () {});

      // Customers
      case 3:
        return _btn('+ Add Customer', filled: true, onTap: () {});

      // Expenses
      case 5:
        return _btn('+ Add Expense', filled: true, onTap: () {});

      // Reports
      case 6:
        return Row(children: [
          _btn('Export CSV', filled: false, onTap: () {}),
          const SizedBox(width: 8),
          _btn('Print Report', filled: true, onTap: () {}),
        ]);

      default:
        return const SizedBox.shrink();
    }
  }

  Widget _btn(
    String label, {
    required bool filled,
    bool danger = false,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        decoration: BoxDecoration(
          color: filled
              ? (danger ? AppColors.red.withOpacity(0.12) : AppColors.primary)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: filled
                ? (danger ? AppColors.red.withOpacity(0.4) : AppColors.primary)
                : C.cardBorder,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: filled
                ? (danger ? AppColors.red : Colors.white)
                : C.text,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _badge(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: TextStyle(color: C.textSub, fontSize: 10)),
          Text(value,
              style: TextStyle(
                  color: color, fontSize: 13, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
