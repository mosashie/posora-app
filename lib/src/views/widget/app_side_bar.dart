import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:posora/src/controllers/dashboard_controller.dart';
import 'package:posora/src/controllers/settings_controller.dart';
import 'package:posora/src/theme/ai_app_theme.dart';

class AppSidebar extends StatelessWidget {
  AppSidebar({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<DashboardController>();
    final settingsController = Get.find<SettingsController>();

    return Container(
      width: 220,
      decoration: BoxDecoration(
        color: C.sidebar,
        border: Border(right: BorderSide(color: C.cardBorder)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── App header ──────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
            child: Row(children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Center(child: Image.asset("assets/logo.png")),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Obx(() {
                    return Text(
                        settingsController.businessName.value ?? 'Posora POS',
                        style: TextStyle(
                            color: C.text,
                            fontSize: 15,
                            fontWeight: FontWeight.w700));
                  }),
                  Text('v1.0',
                      style: TextStyle(color: C.textSub, fontSize: 11)),
                ],
              ),
            ]),
          ),
          Divider(color: C.cardBorder, height: 1),
          const SizedBox(height: 8),

          // ── Nav items ───────────────────────────────────────────────────
          Expanded(
            child: Obx(() {
              final idx = ctrl.selectedNavIndex.value;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _item(ctrl, idx, 0, Icons.dashboard_rounded, 'Dashboard'),
                  _item(ctrl, idx, 1, Icons.point_of_sale_rounded, 'POS'),
                  _item(ctrl, idx, 2, Icons.inventory_2_rounded, 'Products'),
                  _item(ctrl, idx, 3, Icons.people_rounded, 'Customers'),
                  _item(ctrl, idx, 4, Icons.book_rounded, 'Kata'),
                  _item(ctrl, idx, 5, Icons.receipt_long_rounded, 'Sales'),
                  _item(ctrl, idx, 6, Icons.bar_chart_rounded, 'Reports'),
                  _item(ctrl, idx, 7, Icons.money_off_rounded, 'Expenses'),
                  _item(ctrl, idx, 8, Icons.local_shipping_rounded,
                      'Suppliers'), // ← NEW
                  const Spacer(),
                  Divider(color: C.cardBorder, height: 1),
                  const SizedBox(height: 4),
                  _item(ctrl, idx, 9, Icons.settings_rounded,
                      'Settings'), // ← 8→9
                  const SizedBox(height: 8),
                ],
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _item(DashboardController ctrl, int current, int index, IconData icon,
      String label) {
    final isSelected = current == index;
    return GestureDetector(
      onTap: () => ctrl.setNavIndex(index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.primary.withOpacity(0.12)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: isSelected
              ? Border.all(color: AppColors.primary.withOpacity(0.3))
              : null,
        ),
        child: Row(children: [
          Icon(icon,
              size: 18, color: isSelected ? AppColors.primary : C.textSub),
          const SizedBox(width: 10),
          Text(label,
              style: TextStyle(
                  color: isSelected ? AppColors.primary : C.textSub,
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400)),
        ]),
      ),
    );
  }
}
