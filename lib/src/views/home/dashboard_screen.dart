import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:posora/src/controllers/dashboard_controller.dart';
import 'package:posora/src/controllers/notification_controller.dart';
import 'package:posora/src/controllers/supplier_controller.dart';
import 'package:posora/src/routing/app_routes.dart';
import 'package:posora/src/theme/ai_app_theme.dart';
import 'package:posora/src/update/update_dilog.dart';
import 'package:posora/src/views/insight_detail_screen.dart';
import 'package:posora/src/views/notification/notification_screen.dart';
import 'package:posora/src/views/widget/%20expense_revenue_chart.dart';

import 'package:posora/src/views/widget/sale_profit_chart.dart';

import 'package:posora/src/views/widget/kata_table.dart';
import 'package:posora/src/services/version_service.dart';

class DashboardScreen extends StatefulWidget {
  DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  // UI-only for now — just toggles the on-screen mask. Wiring this to a
  // persisted preference / PIN-gated reveal is the "function later" part.
  bool _obscured = false;

  // Only prompt once per app session, even if the user navigates back to
  // this screen again and again.
  static bool _updateCheckedThisSession = false;

  @override
  void initState() {
    super.initState();
    if (!_updateCheckedThisSession) {
      _updateCheckedThisSession = true;
      _checkForUpdate();
    }
  }

  Future<void> _checkForUpdate() async {
    final info = await VersionService.instance.check();
    if (info != null && info.available && mounted) {
      // Wait a beat so this doesn't fight with the initial page transition.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) showUpdateDialog(context, info);
      });
    }
  }

  String _mask(String value) => _obscured ? '••••••' : value;

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<DashboardController>();

    return Container(
      color: C.bg,
      child: Column(children: [
        // ── Top bar ────────────────────────────────────────────────────────
        Container(
          padding: const EdgeInsets.fromLTRB(20, 14, 16, 14),
          decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: C.cardBorder))),
          child: Row(children: [
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Dashboard',
                  style: TextStyle(
                      color: C.text,
                      fontSize: 18,
                      fontWeight: FontWeight.w800)),
              Text(
                _greeting(),
                style: TextStyle(color: C.textSub, fontSize: 12),
              ),
            ]),
            const Spacer(),

            // Show/hide sensitive figures
            GestureDetector(
              onTap: () => setState(() => _obscured = !_obscured),
              child: Container(
                width: 36,
                height: 36,
                margin: const EdgeInsets.only(right: 10),
                decoration: BoxDecoration(
                  color:
                      _obscured ? AppColors.primary.withOpacity(0.12) : C.card,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                      color: _obscured
                          ? AppColors.primary.withOpacity(0.4)
                          : C.cardBorder),
                ),
                child: Icon(
                    _obscured
                        ? Icons.visibility_off_rounded
                        : Icons.visibility_rounded,
                    color: _obscured ? AppColors.primary : C.textSub,
                    size: 16),
              ),
            ),

            // Refresh — reloads real data in the background, then sends
            // you back through the splash screen (the app's own real
            // startup route) for a clean "like a fresh launch" feel.
            GestureDetector(
              onTap: () {
                ctrl.loadDashboard(); // keeps running even after we navigate
                Get.offAllNamed(AppRoutes.splash);
              },
              child: Container(
                width: 36,
                height: 36,
                margin: const EdgeInsets.only(right: 10),
                decoration: BoxDecoration(
                  color: C.card,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: C.cardBorder),
                ),
                child: Icon(Icons.refresh_rounded, color: C.textSub, size: 16),
              ),
            ),
            // Bell icon
            NotificationBell(),
          ]),
        ),

        // ── Body ───────────────────────────────────────────────────────────
        // Always mounted — never disposed/recreated on refresh. Only the
        // individual reactive values inside redraw when new data arrives,
        // instead of the whole subtree (charts included) tearing down and
        // rebuilding from scratch on every single refresh tap.
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              // AI insight — single card, top-ranked by the rule engine.
              // Tapping it opens the same details subpage as before.
              Obx(() {
                if (ctrl.topInsights.isEmpty) return const SizedBox.shrink();
                final top = ctrl.topInsights.first;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: GestureDetector(
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => InsightDetailScreen(insight: top),
                    )),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: top.color.withOpacity(0.07),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: top.color.withOpacity(0.25)),
                      ),
                      child: Row(children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: top.color.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(top.icon, color: top.color, size: 21),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(children: [
                                Icon(Icons.auto_awesome_rounded,
                                    size: 11, color: top.color),
                                const SizedBox(width: 4),
                                Text('AI INSIGHT',
                                    style: TextStyle(
                                        color: top.color,
                                        fontSize: 9,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.8)),
                              ]),
                              const SizedBox(height: 3),
                              Text(top.headline,
                                  style: TextStyle(
                                      color: C.text,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800)),
                              const SizedBox(height: 2),
                              Text(top.detail,
                                  style: TextStyle(
                                      color: C.textSub, fontSize: 12)),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_right_rounded,
                            color: C.textMuted, size: 20),
                      ]),
                    ),
                  ),
                );
              }),

              // KPI cards — 3 per row
              Obx(() => _kpiGrid([
                    _kpi('Today Revenue', 'Rs ${_fmt(ctrl.todaySales.value)}',
                        AppColors.green, Icons.trending_up_rounded),
                    _kpi(
                        'Monthly Revenue',
                        'Rs ${_fmt(ctrl.monthlyExpenses.value)}',
                        AppColors.primary,
                        Icons.account_balance_rounded),
                    _kpi('Today Profit', 'Rs ${_fmt(ctrl.todayProfit.value)}',
                        const Color(0xFF00C896), Icons.show_chart_rounded),
                    _kpi('Pending Kata', 'Rs ${_fmt(ctrl.pendingKata.value)}',
                        AppColors.orange, Icons.book_rounded),
                    _kpi(
                        'Total Expenses',
                        'Rs ${_fmt(ctrl.monthlyExpenses.value)}',
                        AppColors.red,
                        Icons.money_off_rounded),
                    // Was mislabeled "Products" while showing kata customer
                    // count — relabeled to match the real data. A genuine
                    // product-count card needs a field from
                    // DashboardController I don't have visibility into yet.
                    _kpi('Kata Customers', '${ctrl.kataCustomers.value}',
                        AppColors.purple, Icons.people_alt_rounded,
                        isCount: true),
                    // Inventory valuation — sum(costPrice * stock) and
                    // sum(price * stock) across every product, computed in
                    // the controller from data already fetched for the
                    // category breakdown, no extra queries.
                    _kpi(
                        'Inventory Cost',
                        'Rs ${_fmt(ctrl.totalCostValue.value)}',
                        AppColors.blue,
                        Icons.inventory_rounded),
                    _kpi(
                        'Inventory Value',
                        'Rs ${_fmt(ctrl.totalSellValue.value)}',
                        AppColors.primaryLight,
                        Icons.sell_rounded),
                    _kpi('Total Products', '${ctrl.totalProducts.value}',
                        const Color(0xFF06B6D4), Icons.inventory_2_rounded,
                        isCount: true),
                    _kpi('Sold Out', '${ctrl.outOfStockCount.value}',
                        AppColors.red, Icons.remove_shopping_cart_rounded,
                        isCount: true),
                    // Read straight from SupplierController's own list —
                    // Obx tracks reads across any controller, so this stays
                    // reactive without DashboardController needing to
                    // duplicate a supplier fetch of its own.
                    _kpi(
                        'Total Suppliers',
                        '${Get.find<SupplierController>().suppliers.length}',
                        const Color(0xFF14B8A6),
                        Icons.local_shipping_rounded,
                        isCount: true),
                  ])),
              const SizedBox(height: 20),

              // Revenue vs Expenses chart — DYNAMIC Y-axis
              ExpenseRevenueChart(),
              const SizedBox(height: 16),

              // Sales & Profit chart — DYNAMIC Y-axis
              SalesProfitChart(),
              const SizedBox(height: 16),

              // Outstanding Kata table
              OutstandingKataTable(),
              const SizedBox(height: 16),
            ]),
          ),
        ),
      ]),
    );
  }

  /// Lays out any number of KPI cards 3-per-row. If the count isn't a
  /// multiple of 3, the last row just has fewer (still full-width, evenly
  /// split) rather than forcing an empty spacer card.
  Widget _kpiGrid(List<Widget> cards) {
    final rows = <Widget>[];
    for (int i = 0; i < cards.length; i += 3) {
      final end = (i + 3 > cards.length) ? cards.length : i + 3;
      final rowCards = cards.sublist(i, end);
      rows.add(Row(children: [
        for (int j = 0; j < rowCards.length; j++) ...[
          if (j > 0) const SizedBox(width: 12),
          rowCards[j],
        ],
      ]));
      if (end < cards.length) rows.add(const SizedBox(height: 12));
    }
    return Column(children: rows);
  }

  /// [isCount] marks non-monetary values (e.g. a customer count) that stay
  /// visible even when the eye toggle hides revenue figures.
  Widget _kpi(String label, String value, Color color, IconData icon,
          {bool isCount = false}) =>
      Expanded(
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: C.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: C.cardBorder),
            boxShadow: [
              BoxShadow(
                color: color.withOpacity(0.06),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 17),
              ),
              const Spacer(),
              Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
            ]),
            const SizedBox(height: 12),
            Text(isCount ? value : _mask(value),
                style: TextStyle(
                    color: C.text,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3),
                maxLines: 1,
                overflow: TextOverflow.ellipsis),
            const SizedBox(height: 3),
            Text(label,
                style: TextStyle(
                    color: C.textSub,
                    fontSize: 11,
                    fontWeight: FontWeight.w500)),
          ]),
        ),
      );

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning ☀️';
    if (h < 17) return 'Good afternoon 🌤';
    return 'Good evening 🌙';
  }
}

String _fmt(double v) {
  if (v >= 1000) {
    return '${v ~/ 1000},${(v % 1000).toStringAsFixed(0).padLeft(3, '0')}';
  }
  return v.toStringAsFixed(0);
}
