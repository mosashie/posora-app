import 'package:posora/src/views/audit/audit_info_screen.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:posora/src/services/sidebar_service.dart';
import 'package:get/get.dart';
import 'package:posora/src/controllers/auth/auth_controller.dart';
import 'package:posora/src/controllers/customer_controller.dart';
import 'package:posora/src/controllers/dashboard_controller.dart';
import 'package:posora/src/controllers/expense_controller.dart';
import 'package:posora/src/controllers/notification_controller.dart';
import 'package:posora/src/controllers/pos_controller.dart';
import 'package:posora/src/controllers/product_controller.dart';

import 'package:posora/src/controllers/reports_controller.dart';
import 'package:posora/src/controllers/sales_controller.dart';
import 'package:posora/src/controllers/settings_controller.dart';
import 'package:posora/src/controllers/supplier_controller.dart';
import 'package:posora/src/theme/ai_app_theme.dart';
import 'package:posora/src/views/customer/customer_screen.dart';
import 'package:posora/src/views/expenses/expense_screen.dart';

import 'package:posora/src/views/home/dashboard_screen.dart';
import 'package:posora/src/views/kata/kata_screen.dart';
import 'package:posora/src/views/pos/pos_screen.dart';
import 'package:posora/src/views/product/product_screen.dart';

import 'package:posora/src/views/reports/reports_screen.dart';
import 'package:posora/src/views/sales/sales_screen.dart';

import 'package:posora/src/views/settings/pin_lock_screen.dart';
import 'package:posora/src/views/settings/settings_screen.dart';
import 'package:posora/src/views/supplier/supplier_screen.dart';
import 'package:posora/src/views/lan/lan_status.dart';
import 'package:posora/src/views/users/user_management_screen.dart';

import 'package:posora/src/views/widget/app_side_bar.dart';

class AppShell extends StatelessWidget {
  const AppShell({super.key});

  @override
  Widget build(BuildContext context) {
    // Register all controllers
    Get.put(DashboardController(), permanent: true);
    Get.put(PosController(), permanent: true);
    Get.put(ProductsController(), permanent: true);
    Get.put(CustomerController(), permanent: true);
    Get.put(SalesController(), permanent: true);
    Get.put(ExpenseController(), permanent: true);
    Get.put(ReportController(), permanent: true);
    Get.put(NotificationController(), permanent: true);
    Get.put(SupplierController(), permanent: true); // ← NEW

    final ctrl = Get.find<DashboardController>();
    final auth = Get.find<AuthController>();
    SidebarService.instance.bind(ctrl.selectedNavIndex);

    // If the screen we are on is not allowed for this user (fresh login, or
    // the Super Admin just changed their permissions), jump to the first
    // screen they may open.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (auth.loggedIn && !auth.canOpenNav(ctrl.selectedNavIndex.value)) {
        ctrl.setNavIndex(auth.firstAllowedNav());
      }
    });

    return Obx(() {
      auth.currentUser.value; // rebuild when the user / permissions change
      final settingsCtrl = Get.find<SettingsController>();
      settingsCtrl.themeMode.value;

      // PIN lock — blocks everything below until the correct PIN is
      // entered this session. Reading both values here (not only inside
      // PinLockScreen) means this same Obx automatically rebuilds and
      // swaps back to the real app the instant sessionUnlocked flips true,
      // with no extra navigation logic needed.
      if (settingsCtrl.pinEnabled.value &&
          !settingsCtrl.sessionUnlocked.value) {
        return const PinLockScreen();
      }

      if (Platform.isIOS || Platform.isAndroid) {
        return _mobileShell(ctrl);
      }

      final side = SidebarService.instance;
      return CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.keyB, control: true):
              side.toggle,
          const SingleActivator(LogicalKeyboardKey.keyB, meta: true):
              side.toggle,
        },
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: Column(
            children: [
              const LanOfflineBanner(),
              Expanded(
                child: Row(
                  children: [
                    // The menu slides away so the screen can be bigger.
                    Obx(() => ClipRect(
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            curve: Curves.easeOut,
                            width: side.collapsed.value ? 0 : 220,
                            child: OverflowBox(
                              alignment: Alignment.centerLeft,
                              minWidth: 220,
                              maxWidth: 220,
                              child: AppSidebar(),
                            ),
                          ),
                        )),
                    const SidebarToggleTab(),
                    Expanded(child: _screenFor(ctrl.selectedNavIndex.value)),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    });
  }

  Widget _screenFor(int index) {
    // Safety net: even if something sets a nav index directly, a screen the
    // user has no permission for is never built.
    if (!Get.find<AuthController>().canOpenNav(index)) {
      return const _NoAccess();
    }
    switch (index) {
      case 0:
        return DashboardScreen();
      case 1:
        return const PosScreen();
      case 2:
        return ProductsScreen();
      case 3:
        return CustomersScreen();
      case 4:
        return const KataScreen();
      case 5:
        return SalesScreen();
      case 6:
        return const ReportsScreen();
      case 7:
        return ExpensesScreen();
      case 8:
        return SupplierScreen(); // ← NEW
      case 9:
        return SettingsScreen(); // ← shifted from 8
      case 10:
        return const UserManagementScreen();
      case 11:
        return const AuditInfoScreen();
      default:
        return DashboardScreen();
    }
  }

  Widget _mobileShell(DashboardController ctrl) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: _screenFor(ctrl.selectedNavIndex.value),
      bottomNavigationBar: Obx(() => BottomNavigationBar(
            currentIndex: _tabIndex(ctrl.selectedNavIndex.value),
            onTap: (i) => ctrl.setNavIndex(_navIndex(i)),
            type: BottomNavigationBarType.fixed,
            items: const [
              BottomNavigationBarItem(
                  icon: Icon(Icons.dashboard_rounded), label: 'Home'),
              BottomNavigationBarItem(
                  icon: Icon(Icons.point_of_sale_rounded), label: 'POS'),
              BottomNavigationBarItem(
                  icon: Icon(Icons.people_rounded), label: 'Customers'),
              BottomNavigationBarItem(
                  icon: Icon(Icons.receipt_long_rounded), label: 'Sales'),
              BottomNavigationBarItem(
                  icon: Icon(Icons.settings_rounded), label: 'Settings'),
            ],
          )),
    );
  }

  int _tabIndex(int navIndex) {
    switch (navIndex) {
      case 1:
        return 1;
      case 3:
        return 2;
      case 5:
        return 3;
      case 9:
        return 4;
      default:
        return 0;
    }
  }

  int _navIndex(int tabIndex) {
    switch (tabIndex) {
      case 1:
        return 1;
      case 2:
        return 3;
      case 3:
        return 5;
      case 4:
        return 9;
      default:
        return 0;
    }
  }
}

class _NoAccess extends StatelessWidget {
  const _NoAccess();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.lock_rounded, size: 42, color: C.textMuted),
        const SizedBox(height: 12),
        Text('You do not have permission to open this page.',
            style: TextStyle(color: C.textSub, fontSize: 14)),
        const SizedBox(height: 4),
        Text('Ask the Super Admin to allow it for you.',
            style: TextStyle(color: C.textMuted, fontSize: 12)),
      ]),
    );
  }
}


/// The thin tab between the menu and the screen: hides / shows the menu.
class SidebarToggleTab extends StatelessWidget {
  const SidebarToggleTab({super.key});

  @override
  Widget build(BuildContext context) {
    final side = SidebarService.instance;
    return Obx(() {
      final hidden = side.collapsed.value;
      return Tooltip(
        message: hidden ? 'Show menu (Ctrl+B)' : 'Hide menu (Ctrl+B)',
        child: InkWell(
          onTap: side.toggle,
          child: Container(
            width: 22,
            color: C.sidebar,
            padding: const EdgeInsets.only(top: 14),
            alignment: Alignment.topCenter,
            child: Icon(
                hidden ? Icons.menu_rounded : Icons.chevron_left_rounded,
                size: 20,
                color: C.textSub),
          ),
        ),
      );
    });
  }
}
