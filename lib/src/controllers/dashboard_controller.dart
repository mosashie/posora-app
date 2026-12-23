import 'dart:async';
import 'package:get/get.dart';
import 'package:posora/db/database_services.dart';

import 'package:posora/src/models/app_models.dart';
import 'package:posora/src/services/insight_engine.dart';
import 'package:posora/utils/utils.dart';

class DashboardController extends GetxController {
  final _db = DatabaseService.instance;
  StreamSubscription<String>? _sub;

  // ── Nav ───────────────────────────────────────────────────────────────────
  final selectedNavIndex = 0.obs;
  void setNavIndex(int i) => selectedNavIndex.value = i;

  // ── KPI state ─────────────────────────────────────────────────────────────
  final todaySales = 0.0.obs;
  final todayProfit = 0.0.obs;
  final pendingKata = 0.0.obs;
  final monthlyExpenses = 0.0.obs;
  final salesChange = 0.0.obs;
  final profitMargin = 0.0.obs;
  final kataCustomers = 0.obs;
  final expenseChange = 0.0.obs;
  final isLoading = false.obs;
  final monthlyRevenue = 0.0.obs;
  final totalProducts = 0.obs;
  final outOfStockCount = 0.obs; // products where stock <= 0
  final totalCostValue = 0.0.obs; // sum(costPrice * stock) across all products
  final totalSellValue = 0.0.obs; // sum(price * stock) across all products

  // ── AI insight ────────────────────────────────────────────────────────────
  final insightMessage = 'Loading your store summary...'.obs;
  final insightSubtext = ''.obs;
  final topInsights = <Insight>[].obs;

  // ── Weekly chart data ─────────────────────────────────────────────────────
  final weeklySalesData = <Map<String, dynamic>>[].obs;
  final weeklyExpenseData = <Map<String, dynamic>>[].obs;

  // ── Category breakdown ────────────────────────────────────────────────────
  final categories = <String, double>{}.obs;

  // ── Kata table ────────────────────────────────────────────────────────────
  final kataList = <CustomerModel>[].obs;

  @override
  void onInit() {
    super.onInit();
    loadDashboard();
    // Auto-reload whenever a sale or expense is recorded
    _sub = _db.onDataChange.listen((table) {
      if (table == 'sales' || table == 'expenses') {
        loadDashboard();
      }
    });
  }

  @override
  void onClose() {
    _sub?.cancel();
    super.onClose();
  }

  Future<void> loadDashboard() async {
    isLoading.value = true;
    try {
      final now = DateTime.now();
      final today = startOfDay(now);
      final todayEnd = endOfDay(now);

      // Today sales
      final todaySalesList = await _db.getSalesByDateRange(today, todayEnd);
      final todayTotal = todaySalesList.fold(0.0, (s, sale) => s + sale.total);
      todaySales.value = todayTotal;
      // REAL profit: sale price − cost price of what was sold, with
      // returns netted out (see SaleDao.grossProfit).
      final todayGP = await _db.getGrossProfit(from: today, to: todayEnd);
      todayProfit.value = todayGP;
      profitMargin.value = todayTotal > 0 ? (todayGP / todayTotal * 100) : 0;

      // vs yesterday
      final yesterday = today.subtract(const Duration(days: 1));
      final yestSales = await _db.getSalesByDateRange(
          yesterday, startOfDay(now).subtract(const Duration(seconds: 1)));
      final yestTotal = yestSales.fold(0.0, (s, sale) => s + sale.total);
      salesChange.value =
          yestTotal > 0 ? ((todayTotal - yestTotal) / yestTotal * 100) : 0;

      // Kata outstanding
      final customers = await _db.getCustomers();
      final kataTotal = customers.fold(0.0, (s, c) => s + c.kataBalance);
      pendingKata.value = kataTotal;
      kataCustomers.value = customers.where((c) => c.kataBalance > 0).length;
      kataList.assignAll(
          customers.where((c) => c.kataBalance > 0).take(5).toList());

      // Monthly expenses
      final monthStart = startOfMonth(now);
      final monthEnd = endOfMonth(now);
      final expTotal = await _db.getExpensesTotal(monthStart, monthEnd);
      monthlyExpenses.value = expTotal;

      // Last month expenses for change %
      final lastMonthStart = startOfMonth(DateTime(now.year, now.month - 1));
      final lastMonthEnd = endOfMonth(DateTime(now.year, now.month - 1));
      final lastExpTotal =
          await _db.getExpensesTotal(lastMonthStart, lastMonthEnd);
      expenseChange.value = lastExpTotal > 0
          ? ((expTotal - lastExpTotal) / lastExpTotal * 100)
          : 0;

      // Weekly chart (last 7 days)
      final weekData = <Map<String, dynamic>>[];
      const dayLabels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      for (int i = 6; i >= 0; i--) {
        final day = today.subtract(Duration(days: i));
        final dayEnd = endOfDay(day);
        final sales = await _db.getSalesByDateRange(day, dayEnd);
        final rev = sales.fold(0.0, (s, sale) => s + sale.total);
        final profit = await _db.getGrossProfit(from: day, to: dayEnd);
        weekData.add({
          'day': dayLabels[day.weekday - 1],
          'revenue': rev,
          'profit': profit
        });
      }
      weeklySalesData.assignAll(weekData);
      final monthSales = await _db.getSalesByDateRange(monthStart, monthEnd);
      monthlyRevenue.value = monthSales.fold(0.0, (s, sale) => s + sale.total);

      // Weekly expense chart (last 4 weeks)
      final expWeekData = <Map<String, dynamic>>[];
      for (int i = 3; i >= 0; i--) {
        final wStart = today.subtract(Duration(days: (i + 1) * 7 - 1));
        final wEnd = endOfDay(today.subtract(Duration(days: i * 7)));
        final rev = await _db.getTotalRevenue(from: wStart, to: wEnd);
        final exp = await _db.getExpensesTotal(wStart, wEnd);
        expWeekData
            .add({'week': 'Wk ${4 - i}', 'revenue': rev, 'expense': exp});
      }
      weeklyExpenseData.assignAll(expWeekData);

      // Top categories (by product count for now)
      final allProducts = await _db.getProducts();
      final allCats = await _db.getCategories();
      final catMap = <String, double>{};
      for (final cat in allCats) {
        final count = allProducts.where((p) => p.categoryId == cat.id).length;
        if (count > 0) catMap[cat.name] = count.toDouble();
      }
      final totalProd = catMap.values.fold(0.0, (s, v) => s + v);
      categories.assignAll({
        for (final e in catMap.entries)
          e.key: totalProd > 0 ? e.value / totalProd : 0
      });
      totalProducts.value = allProducts.length;
      outOfStockCount.value = allProducts.where((p) => p.stock <= 0).length;
      totalCostValue.value =
          allProducts.fold(0.0, (s, p) => s + (p.costPrice * p.stock));
      totalSellValue.value =
          allProducts.fold(0.0, (s, p) => s + (p.price * p.stock));

      // AI insight (legacy single-message field, kept for anything still using it)
      _buildInsight(todayTotal, yestTotal, kataTotal, kataCustomers.value);

      // Rule-based insight engine — reuses the data already fetched above,
      // no extra queries needed.
      topInsights.assignAll(InsightEngine.evaluate(
        todaySales: todayTotal,
        yesterdaySales: yestTotal,
        salesChangePct: salesChange.value,
        weeklySalesData: weekData,
        kataCustomers: customers.where((c) => c.kataBalance > 0).toList(),
        expenseChangePct: expenseChange.value,
        products: allProducts,
      ));
    } catch (e) {
      insightMessage.value = 'Could not load dashboard data';
      insightSubtext.value = e.toString();
    } finally {
      isLoading.value = false;
    }
  }

  void _buildInsight(
      double today, double yesterday, double kata, int kataCust) {
    if (today > yesterday && yesterday > 0) {
      final pct = ((today - yesterday) / yesterday * 100).toStringAsFixed(1);
      insightMessage.value =
          'Sales are up $pct% compared to yesterday — great day!';
    } else if (yesterday > 0) {
      final pct = ((yesterday - today) / yesterday * 100).toStringAsFixed(1);
      insightMessage.value = 'Sales are down $pct% compared to yesterday.';
    } else {
      insightMessage.value = 'Welcome back! Your store is open and ready.';
    }
    final parts = <String>[];
    if (kataCust > 0) parts.add('$kataCust customers have unpaid kata');
    insightSubtext.value = parts.join(' · ');
  }
}
