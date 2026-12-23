import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:posora/src/controllers/dashboard_controller.dart';
import 'package:posora/src/controllers/settings_controller.dart';
import 'package:posora/src/theme/ai_app_theme.dart';
import 'package:posora/src/views/expenses/expense_screen.dart';
import 'package:posora/src/views/kata/kata_screen.dart';
import 'package:posora/src/views/mobile/dashboard/mobileDashboard.dart';
import 'package:posora/src/views/mobile/mobile_customer.dart';
import 'package:posora/src/views/mobile/mobile_reports.dart';
import 'package:posora/src/views/mobile/mobile_sales.dart';

import 'package:posora/src/views/pos/pos_screen.dart';
import 'package:posora/src/views/product/product_screen.dart';

import 'package:posora/src/views/reports/reports_screen.dart';
import 'package:posora/src/views/sales/sales_screen.dart';
import 'package:posora/src/views/settings/settings_screen.dart';

// ─── Nav item model ───────────────────────────────────────────────────────────

class _NavItem {
  final int index;
  final IconData icon;
  final IconData activeIcon;
  final String label;
  const _NavItem({
    required this.index,
    required this.icon,
    required this.activeIcon,
    required this.label,
  });
}

// ═══════════════════════════════════════════════════════════════════════════════
//  MobileShell — Bottom nav + full-screen pages
// ═══════════════════════════════════════════════════════════════════════════════

class MobileShell extends StatefulWidget {
  const MobileShell({super.key});

  @override
  State<MobileShell> createState() => _MobileShellState();
}

class _MobileShellState extends State<MobileShell> {
  int _tab = 0; // bottom tab index (0-4)

  // Bottom nav tabs — most important 5 screens
  static const _tabs = [
    _NavItem(
        index: 0,
        icon: Icons.dashboard_outlined,
        activeIcon: Icons.dashboard_rounded,
        label: 'Home'),
    _NavItem(
        index: 1,
        icon: Icons.point_of_sale_outlined,
        activeIcon: Icons.point_of_sale_rounded,
        label: 'POS'),
    _NavItem(
        index: 3,
        icon: Icons.people_outline,
        activeIcon: Icons.people_rounded,
        label: 'Customers'),
    _NavItem(
        index: 8,
        icon: Icons.receipt_long_outlined,
        activeIcon: Icons.receipt_long_rounded,
        label: 'Sales'),
    _NavItem(
        index: 99,
        icon: Icons.menu_rounded,
        activeIcon: Icons.menu_rounded,
        label: 'More'),
  ];

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<DashboardController>();

    return Obx(() {
      Get.find<SettingsController>().themeMode.value;
      final navIndex = ctrl.selectedNavIndex.value;

      return Scaffold(
        backgroundColor: C.bg,
        body: SafeArea(child: _bodyFor(navIndex)),
        bottomNavigationBar: _BottomNav(
          currentTab: _tab,
          onTap: (i) {
            setState(() => _tab = i);
            if (i == 4) {
              // More — show drawer/sheet
              _showMoreSheet(context, ctrl);
            } else {
              ctrl.setNavIndex(_tabs[i].index);
            }
          },
        ),
      );
    });
  }

  Widget _bodyFor(int navIndex) {
    switch (navIndex) {
      case 0:
        return _MobilePage(title: 'Dashboard', child: MobileDashboard());
      case 1:
        return const PosScreen();
      case 2:
        return _MobilePage(title: 'Products', child: ProductsScreen());
      case 3:
        return _MobilePage(title: 'Customers', child: MobileCustomers());
      case 4:
        return const _MobilePage(title: 'Kata', child: KataScreen());
      case 5:
        return _MobilePage(title: 'Expenses', child: ExpensesScreen());
      case 6:
        return _MobilePage(title: 'Reports', child: MobileReports());
      case 7:
        return _MobilePage(title: 'Settings', child: SettingsScreen());
      case 8:
        return _MobilePage(title: 'Sales', child: MobileSales());
      default:
        return _MobilePage(title: 'Dashboard', child: MobileDashboard());
    }
  }

  void _showMoreSheet(BuildContext context, DashboardController ctrl) {
    showModalBottomSheet(
      context: context,
      backgroundColor: C.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _MoreSheet(
        onNavigate: (index) {
          ctrl.setNavIndex(index);
          setState(() {
            // Keep More tab selected visually
          });
          Navigator.pop(context);
        },
      ),
    );
  }
}

// ─── Mobile page wrapper — adds AppBar ───────────────────────────────────────

class _MobilePage extends StatelessWidget {
  final String title;
  final Widget child;
  const _MobilePage({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      _MobileAppBar(title: title),
      Expanded(child: child),
    ]);
  }
}

class _MobileAppBar extends StatelessWidget {
  final String title;
  _MobileAppBar({required this.title});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: C.card,
        border: Border(bottom: BorderSide(color: C.cardBorder)),
      ),
      child: Row(children: [
        Obx(() {
          final name = Get.find<SettingsController>().businessName.value;
          return Row(children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Center(
                child: Text(
                  name.isNotEmpty ? name[0].toUpperCase() : 'D',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w800),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Text(title,
                style: TextStyle(
                    color: C.text, fontSize: 18, fontWeight: FontWeight.w700)),
          ]);
        }),
        const Spacer(),
        // Notification bell placeholder
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: C.bg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: C.cardBorder),
          ),
          child: Icon(Icons.notifications_outlined, color: C.textSub, size: 18),
        ),
      ]),
    );
  }
}

// ─── Bottom navigation ────────────────────────────────────────────────────────

class _BottomNav extends StatelessWidget {
  final int currentTab;
  final ValueChanged<int> onTap;

  _BottomNav({required this.currentTab, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 64 + MediaQuery.of(context).padding.bottom,
      decoration: BoxDecoration(
        color: C.card,
        border: Border(top: BorderSide(color: C.cardBorder)),
      ),
      child: Row(
        children: _MobileShellState._tabs.asMap().entries.map((e) {
          final i = e.key;
          final item = e.value;
          final sel = currentTab == i;
          return Expanded(
            child: GestureDetector(
              onTap: () => onTap(i),
              behavior: HitTestBehavior.opaque,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: sel
                        ? BoxDecoration(
                            color: AppColors.primary.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(20),
                          )
                        : null,
                    child: Icon(
                      sel ? item.activeIcon : item.icon,
                      color: sel ? AppColors.primary : C.textSub,
                      size: 22,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(item.label,
                      style: TextStyle(
                          color: sel ? AppColors.primary : C.textSub,
                          fontSize: 10,
                          fontWeight: sel ? FontWeight.w600 : FontWeight.w400)),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

// ─── More sheet ───────────────────────────────────────────────────────────────

class _MoreSheet extends StatelessWidget {
  final ValueChanged<int> onNavigate;
  _MoreSheet({required this.onNavigate});

  static const _items = [
    (icon: Icons.grid_view_rounded, label: 'Products', index: 2),
    (icon: Icons.book_rounded, label: 'Kata', index: 4),
    (icon: Icons.money_off_rounded, label: 'Expenses', index: 5),
    (icon: Icons.bar_chart_rounded, label: 'Reports', index: 6),
    (icon: Icons.settings_rounded, label: 'Settings', index: 7),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        // Handle
        Container(
          width: 40,
          height: 4,
          margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(
              color: C.cardBorder, borderRadius: BorderRadius.circular(2)),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: Text('More',
              style: TextStyle(
                  color: C.text, fontSize: 16, fontWeight: FontWeight.w700)),
        ),
        const SizedBox(height: 12),
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 3,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.4,
          children: _items
              .map((item) => GestureDetector(
                    onTap: () => onNavigate(item.index),
                    child: Container(
                      decoration: BoxDecoration(
                        color: C.bg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: C.cardBorder),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: AppColors.primary.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(item.icon,
                                color: AppColors.primary, size: 20),
                          ),
                          const SizedBox(height: 6),
                          Text(item.label,
                              style: TextStyle(
                                  color: C.text,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500)),
                        ],
                      ),
                    ),
                  ))
              .toList(),
        ),
      ]),
    );
  }
}
