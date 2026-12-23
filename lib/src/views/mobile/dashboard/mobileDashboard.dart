import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:posora/src/controllers/dashboard_controller.dart';
import 'package:posora/src/controllers/settings_controller.dart';
import 'package:posora/src/theme/ai_app_theme.dart';

class MobileDashboard extends StatelessWidget {
  MobileDashboard({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<DashboardController>();

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: ctrl.loadDashboard,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Greeting ──────────────────────────────────────────────
            Obx(() {
              final name = Get.find<SettingsController>().businessName.value;
              return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Good ${_greeting()},',
                        style: TextStyle(color: C.textSub, fontSize: 13)),
                    Text(name,
                        style: TextStyle(
                            color: C.text,
                            fontSize: 22,
                            fontWeight: FontWeight.w800)),
                  ]);
            }),
            const SizedBox(height: 16),

            // ── Today KPIs ────────────────────────────────────────────
            Obx(() {
              ctrl.isLoading.value;
              return Row(children: [
                _kpi('Today Sales', 'Rs ${_fmt(ctrl.todaySales.value)}',
                    Icons.trending_up_rounded, AppColors.green,
                    flex: 2),
                const SizedBox(width: 10),
                _kpi('Pending Kata', 'Rs ${_fmt(ctrl.pendingKata.value)}',
                    Icons.book_rounded, AppColors.orange,
                    flex: 2),
              ]);
            }),
            const SizedBox(height: 10),
            Obx(() => Row(children: [
                  _kpi('Today Profit', 'Rs ${_fmt(ctrl.todayProfit.value)}',
                      Icons.account_balance_rounded, AppColors.primary,
                      flex: 2),
                  const SizedBox(width: 10),
                  _kpi('Expenses', 'Rs ${_fmt(ctrl.monthlyExpenses.value)}',
                      Icons.money_off_rounded, AppColors.red,
                      flex: 2),
                ])),
            const SizedBox(height: 20),

            // ── Quick actions ─────────────────────────────────────────
            Text('Quick Actions',
                style: TextStyle(
                    color: C.text, fontSize: 14, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            Row(children: [
              _action(
                  'New Sale',
                  Icons.add_shopping_cart_rounded,
                  AppColors.primary,
                  () => Get.find<DashboardController>().setNavIndex(1)),
              const SizedBox(width: 10),
              _action('Products', Icons.inventory_2_rounded, AppColors.green,
                  () => Get.find<DashboardController>().setNavIndex(2)),
              const SizedBox(width: 10),
              _action('Customers', Icons.people_rounded, AppColors.orange,
                  () => Get.find<DashboardController>().setNavIndex(3)),
              const SizedBox(width: 10),
              _action('Reports', Icons.bar_chart_rounded, AppColors.purple,
                  () => Get.find<DashboardController>().setNavIndex(6)),
            ]),
            const SizedBox(height: 20),

            // ── Kata overdue ──────────────────────────────────────────
            Obx(() {
              final list = ctrl.kataList.toList();
              if (list.isEmpty) return const SizedBox.shrink();
              return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Text('Kata Due',
                          style: TextStyle(
                              color: C.text,
                              fontSize: 14,
                              fontWeight: FontWeight.w700)),
                      const Spacer(),
                      GestureDetector(
                        onTap: () => ctrl.setNavIndex(4),
                        child: Text('See all',
                            style: const TextStyle(
                                color: AppColors.primary, fontSize: 12)),
                      ),
                    ]),
                    const SizedBox(height: 10),
                    ...list.take(3).map((c) => Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 11),
                          decoration: BoxDecoration(
                            color: C.card,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: C.cardBorder),
                          ),
                          child: Row(children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: AppColors.red.withOpacity(0.1),
                                shape: BoxShape.circle,
                              ),
                              child: Center(
                                  child: Text(c.initials,
                                      style: const TextStyle(
                                          color: AppColors.red,
                                          fontWeight: FontWeight.w700))),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                  Text(c.name,
                                      style: TextStyle(
                                          color: C.text,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w500)),
                                  Text(c.phone,
                                      style: TextStyle(
                                          color: C.textSub, fontSize: 11)),
                                ])),
                            Text('Rs ${_fmt(c.kataBalance)}',
                                style: const TextStyle(
                                    color: AppColors.red,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700)),
                          ]),
                        )),
                  ]);
            }),
          ],
        ),
      ),
    );
  }

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Morning';
    if (h < 17) return 'Afternoon';
    return 'Evening';
  }

  Widget _kpi(String label, String value, IconData icon, Color color,
          {int flex = 1}) =>
      Expanded(
        flex: flex,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: color.withOpacity(0.08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: color.withOpacity(0.2)),
          ),
          child: Row(children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: color.withOpacity(0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 18),
            ),
            const SizedBox(width: 10),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(value,
                      style: TextStyle(
                          color: color,
                          fontSize: 14,
                          fontWeight: FontWeight.w800),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  Text(label, style: TextStyle(color: C.textSub, fontSize: 10)),
                ])),
          ]),
        ),
      );

  Widget _action(
          String label, IconData icon, Color color, VoidCallback onTap) =>
      Expanded(
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(
              color: C.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: C.cardBorder),
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(height: 6),
              Text(label,
                  style: TextStyle(
                      color: C.text, fontSize: 11, fontWeight: FontWeight.w500),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
            ]),
          ),
        ),
      );

  String _fmt(double v) {
    if (v >= 1000)
      return '${v ~/ 1000},${(v % 1000).toStringAsFixed(0).padLeft(3, '0')}';
    return v.toStringAsFixed(0);
  }
}
