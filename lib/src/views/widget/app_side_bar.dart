import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:posora/src/controllers/auth/auth_controller.dart';
import 'package:posora/src/controllers/dashboard_controller.dart';
import 'package:posora/src/controllers/settings_controller.dart';
import 'package:posora/src/theme/ai_app_theme.dart';
import 'package:posora/src/views/auth/change_password_dialog.dart';
import 'package:posora/src/views/lan/lan_status.dart';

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
              // Expanded + ellipsis: a long store name must never overflow.
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Obx(() {
                      final name = settingsController.businessName.value;
                      return Tooltip(
                        message: name,
                        child: Text(
                            name.trim().isEmpty ? 'Posora POS' : name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: C.text,
                                fontSize: 15,
                                fontWeight: FontWeight.w700)),
                      );
                    }),
                    Text('v1.0',
                        style: TextStyle(color: C.textSub, fontSize: 11)),
                  ],
                ),
              ),
            ]),
          ),
          Divider(color: C.cardBorder, height: 1),
          const SizedBox(height: 8),

          // ── Nav items ───────────────────────────────────────────────────
          // Scrolls when the window is short; items the user may not open
          // (see AuthController.canOpenNav) are simply not shown.
          Expanded(
            child: Obx(() {
              final idx = ctrl.selectedNavIndex.value;
              final auth = Get.find<AuthController>();
              auth.currentUser.value; // rebuild on login / permission change
              Widget nav(int i, IconData icon, String label) =>
                  auth.canOpenNav(i)
                      ? _item(ctrl, idx, i, icon, label)
                      : const SizedBox.shrink();
              return LayoutBuilder(builder: (context, box) {
                return SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: box.maxHeight),
                    child: IntrinsicHeight(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          nav(0, Icons.dashboard_rounded, 'Dashboard'),
                          nav(1, Icons.point_of_sale_rounded, 'POS'),
                          nav(2, Icons.inventory_2_rounded, 'Products'),
                          nav(3, Icons.people_rounded, 'Customers'),
                          nav(4, Icons.book_rounded, 'Kata'),
                          nav(5, Icons.receipt_long_rounded, 'Sales'),
                          nav(6, Icons.bar_chart_rounded, 'Reports'),
                          nav(7, Icons.money_off_rounded, 'Expenses'),
                          nav(8, Icons.local_shipping_rounded, 'Suppliers'),
                          nav(11, Icons.fact_check_rounded, 'Audit'),
                          const Spacer(),
                          Divider(color: C.cardBorder, height: 1),
                          const SizedBox(height: 4),
                          nav(10, Icons.admin_panel_settings_rounded, 'Users'),
                          nav(9, Icons.settings_rounded, 'Settings'),
                          const SizedBox(height: 6),
                          const LanStatusChip(),
                          Divider(color: C.cardBorder, height: 1),
                          _userChip(auth),
                        ],
                      ),
                    ),
                  ),
                );
              });
            }),
          ),
        ],
      ),
    );
  }

  // ── Logged-in user (bottom of the sidebar) ────────────────────────────────
  Widget _userChip(AuthController auth) {
    final u = auth.currentUser.value;
    if (u == null) return const SizedBox(height: 8);
    return PopupMenuButton<String>(
      tooltip: 'Account',
      color: C.card,
      offset: const Offset(0, -110),
      onSelected: (v) {
        if (v == 'password') {
          Get.dialog(const ChangePasswordDialog());
        } else if (v == 'logout') {
          auth.logout();
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem(
          value: 'password',
          child: Row(children: [
            Icon(Icons.key_rounded, size: 16, color: C.textSub),
            const SizedBox(width: 10),
            Text('Change my password',
                style: TextStyle(color: C.text, fontSize: 13)),
          ]),
        ),
        PopupMenuItem(
          value: 'logout',
          child: Row(children: [
            const Icon(Icons.logout_rounded, size: 16, color: AppColors.red),
            const SizedBox(width: 10),
            const Text('Log out',
                style: TextStyle(color: AppColors.red, fontSize: 13)),
          ]),
        ),
      ],
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        child: Row(children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: u.role.color.withOpacity(0.15),
            child: Text(u.initials,
                style: TextStyle(
                    color: u.role.color,
                    fontSize: 11,
                    fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(u.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: C.text,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700)),
                  Text(u.role.label,
                      style: TextStyle(color: u.role.color, fontSize: 10.5)),
                ]),
          ),
          Icon(Icons.unfold_more_rounded, size: 16, color: C.textMuted),
        ]),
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
