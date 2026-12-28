import 'dart:async';
import 'package:get/get.dart';
import 'package:posora/db/database_services.dart';
import 'package:posora/src/models/app_models.dart';
import 'package:posora/utils/utils.dart';

// ─── Enums & data classes ────────────────────────────────────────────────────

enum ReportPeriod { week, month, year }

extension ReportPeriodX on ReportPeriod {
  String get label {
    switch (this) {
      case ReportPeriod.week:
        return 'This Week';
      case ReportPeriod.month:
        return 'This Month';
      case ReportPeriod.year:
        return 'This Year';
    }
  }
}

class ChartPoint {
  final String label;
  final double revenue;
  final double expenses;
  final double profit;
  const ChartPoint(
      {required this.label,
      required this.revenue,
      required this.expenses,
      required this.profit});
}

class PaymentBreakdown {
  final String method;
  final double amount;
  final int count;
  const PaymentBreakdown(
      {required this.method, required this.amount, required this.count});
}

class TopProduct {
  final String name;
  final int qty;
  final double revenue;
  const TopProduct(
      {required this.name, required this.qty, required this.revenue});
}

// ─── Controller ───────────────────────────────────────────────────────────────

class ReportController extends GetxController {
  final _db = DatabaseService.instance;
  StreamSubscription<String>? _dataSub;

  final selectedPeriod = ReportPeriod.month.obs;
  // Start on the CURRENT month / year (was fixed to April 2026, so "This
  // Month" showed an old month with no sales).
  final selectedMonth = DateTime(DateTime.now().year, DateTime.now().month).obs;
  final selectedYear = DateTime.now().year.obs;
  final isLoading = false.obs;

  // Cached results — refreshed when period changes
  final _totalRevenue = 0.0.obs;
  final _cashRevenue = 0.0.obs;
  final _kataRevenue = 0.0.obs;
  final _totalExpenses = 0.0.obs;
  final _grossProfit = 0.0.obs; // sale price − cost price, returns netted out
  final _totalKataOutstanding = 0.0.obs;
  final _chartData = <ChartPoint>[].obs;
  final _paymentBreakdown = <PaymentBreakdown>[].obs;
  final _salaryExpenses = 0.0.obs;
  final _billExpenses = 0.0.obs;
  final _otherExpenses = 0.0.obs;
  final _topProducts = <TopProduct>[].obs;
  final _activeCustomers = 0.obs;
  final _newCustomers = 0.obs;
  final _kataCustomerCount = 0.obs;
  final _topCustomer = Rxn<CustomerModel>();
  final _overdueKata = <CustomerModel>[].obs;

  // Public getters — read by Obx in views
  double get totalRevenue => _totalRevenue.value;
  double get cashRevenue => _cashRevenue.value;
  double get kataRevenue => _kataRevenue.value;
  double get totalExpenses => _totalExpenses.value;
  double get grossProfit => _grossProfit.value;
  // Net profit = real profit on goods − expenses (NOT revenue − expenses).
  double get netProfit => _grossProfit.value - _totalExpenses.value;
  double get profitMargin =>
      _totalRevenue.value > 0 ? (netProfit / _totalRevenue.value * 100) : 0;
  double get totalKataOutstanding => _totalKataOutstanding.value;
  int get kataCustomerCount => _kataCustomerCount.value;
  List<ChartPoint> get chartData => _chartData.toList();
  List<PaymentBreakdown> get paymentBreakdown => _paymentBreakdown.toList();
  double get salaryExpenses => _salaryExpenses.value;
  double get billExpenses => _billExpenses.value;
  double get otherExpenses => _otherExpenses.value;
  List<TopProduct> get topProducts => _topProducts.toList();
  int get activeCustomers => _activeCustomers.value;
  int get newCustomers => _newCustomers.value;
  CustomerModel? get topCustomer => _topCustomer.value;
  List<CustomerModel> get overdueKataCustomers => _overdueKata.toList();

  // ── Obx-safe getters — read .value so GetX subscribes ────────────────────
  double get obxTotalRevenue {
    selectedPeriod.value;
    selectedMonth.value;
    selectedYear.value;
    return totalRevenue;
  }

  double get obxCashRevenue {
    selectedPeriod.value;
    selectedMonth.value;
    selectedYear.value;
    return cashRevenue;
  }

  double get obxKataRevenue {
    selectedPeriod.value;
    selectedMonth.value;
    selectedYear.value;
    return kataRevenue;
  }

  double get obxTotalExpenses {
    selectedPeriod.value;
    selectedMonth.value;
    selectedYear.value;
    return totalExpenses;
  }

  double get obxNetProfit {
    selectedPeriod.value;
    selectedMonth.value;
    selectedYear.value;
    return netProfit;
  }

  double get obxProfitMargin {
    selectedPeriod.value;
    selectedMonth.value;
    selectedYear.value;
    return profitMargin;
  }

  double get obxOutstanding {
    selectedPeriod.value;
    return totalKataOutstanding;
  }

  int get obxKataCount {
    selectedPeriod.value;
    return kataCustomerCount;
  }

  List<ChartPoint> get obxChartData {
    selectedPeriod.value;
    selectedMonth.value;
    selectedYear.value;
    return chartData;
  }

  List<PaymentBreakdown> get obxPaymentBreakdown {
    selectedPeriod.value;
    selectedMonth.value;
    selectedYear.value;
    return paymentBreakdown;
  }

  double get obxSalaryExp {
    selectedPeriod.value;
    selectedMonth.value;
    selectedYear.value;
    return salaryExpenses;
  }

  double get obxBillExp {
    selectedPeriod.value;
    selectedMonth.value;
    selectedYear.value;
    return billExpenses;
  }

  double get obxOtherExp {
    selectedPeriod.value;
    selectedMonth.value;
    selectedYear.value;
    return otherExpenses;
  }

  List<TopProduct> get obxTopProducts {
    selectedPeriod.value;
    selectedMonth.value;
    selectedYear.value;
    return topProducts;
  }

  int get obxActiveCustomers {
    selectedPeriod.value;
    return activeCustomers;
  }

  int get obxNewCustomers {
    selectedPeriod.value;
    selectedMonth.value;
    selectedYear.value;
    return newCustomers;
  }

  CustomerModel? get obxTopCustomer {
    selectedPeriod.value;
    return topCustomer;
  }

  List<CustomerModel> get obxOverdueKata {
    selectedPeriod.value;
    return overdueKataCustomers;
  }

  @override
  void onInit() {
    super.onInit();
    loadReport();
    // Auto-reload when period changes
    ever(selectedPeriod, (_) => loadReport());
    ever(selectedMonth, (_) => loadReport());
    ever(selectedYear, (_) => loadReport());
    // Auto-reload on new sales or expenses
    _dataSub = _db.onDataChange.listen((_) => loadReport());
  }

  @override
  void onClose() {
    _dataSub?.cancel();
    super.onClose();
  }

  // ── Date range ────────────────────────────────────────────────────────────

  DateTime get _from {
    switch (selectedPeriod.value) {
      case ReportPeriod.week:
        return startOfWeek(DateTime.now());
      case ReportPeriod.month:
        return startOfMonth(selectedMonth.value);
      case ReportPeriod.year:
        return startOfYear(DateTime(selectedYear.value));
    }
  }

  DateTime get _to {
    switch (selectedPeriod.value) {
      case ReportPeriod.week:
        return endOfDay(_from.add(const Duration(days: 6)));
      case ReportPeriod.month:
        return endOfMonth(selectedMonth.value);
      case ReportPeriod.year:
        return endOfYear(DateTime(selectedYear.value));
    }
  }

  // ── Load all report data ──────────────────────────────────────────────────

  Future<void> loadReport() async {
    isLoading.value = true;
    try {
      final from = _from;
      final to = _to;

      // Revenue
      final sales = await _db.getSalesByDateRange(from, to);
      final allSales = sales;

      final revTotal = allSales.fold(0.0, (s, sale) => s + sale.total);
      _totalRevenue.value = revTotal;
      _grossProfit.value = await _db.getGrossProfit(from: from, to: to);

      // Cash vs kata
      _cashRevenue.value = allSales
          .where((s) => s.paymentMethod == 'Cash')
          .fold(0.0, (s, sale) => s + sale.total);
      _kataRevenue.value = allSales
          .where((s) => s.paymentMethod == 'Kata')
          .fold(0.0, (s, sale) => s + sale.total);

      // Expenses
      final expTotal = await _db.getExpensesTotal(from, to);
      _totalExpenses.value = expTotal;

      // Expense by category
      final expBycat = await _db.getExpensesByCategory(from, to);
      _salaryExpenses.value = expBycat['salary'] ?? 0;
      _billExpenses.value = expBycat['bill'] ?? 0;
      _otherExpenses.value = expBycat['other'] ?? 0;

      // Payment breakdown
      final revByMethod =
          await _db.getRevenueByPaymentMethod(from: from, to: to);
      // Count per method from sales list
      final methodCount = <String, int>{};
      for (final s in allSales) {
        methodCount[s.paymentMethod] = (methodCount[s.paymentMethod] ?? 0) + 1;
      }
      final breakdown = revByMethod.entries
          .map((e) => PaymentBreakdown(
                method: e.key,
                amount: e.value,
                count: methodCount[e.key] ?? 0,
              ))
          .toList()
        ..sort((a, b) => b.amount.compareTo(a.amount));
      _paymentBreakdown.assignAll(breakdown);

      // Chart data
      final chartPts = await _buildChartData(from, to);
      _chartData.assignAll(chartPts);

      // Top products
      final topRaw = await _db.getTopProducts(from: from, to: to, limit: 8);
      _topProducts.assignAll(topRaw
          .map((r) => TopProduct(
                name: r['product_name'] as String,
                qty: (r['total_qty'] as num).toInt(),
                revenue: (r['total_revenue'] as num).toDouble(),
              ))
          .toList());

      // Customer stats
      final allCustomers = await _db.getCustomers();
      _totalKataOutstanding.value =
          allCustomers.fold(0.0, (s, c) => s + c.kataBalance);
      _kataCustomerCount.value =
          allCustomers.where((c) => c.kataBalance > 0).length;
      _activeCustomers.value = allCustomers.where((c) => c.isActive).length;
      _newCustomers.value = allCustomers
          .where(
              (c) => !c.joinedDate.isBefore(from) && !c.joinedDate.isAfter(to))
          .length;

      if (allCustomers.isNotEmpty) {
        _topCustomer.value =
            allCustomers.reduce((a, b) => a.totalSpent > b.totalSpent ? a : b);
      }
      _overdueKata.assignAll(
          allCustomers.where((c) => c.kataBalance > 0).take(4).toList());
    } catch (e) {
      // silently fail — show zeros
    } finally {
      isLoading.value = false;
    }
  }

  Future<List<ChartPoint>> _buildChartData(DateTime from, DateTime to) async {
    switch (selectedPeriod.value) {
      case ReportPeriod.week:
        const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
        return Future.wait(List.generate(7, (i) async {
          final day = from.add(Duration(days: i));
          final rev = await _db.getTotalRevenue(
              from: startOfDay(day), to: endOfDay(day));
          final exp =
              await _db.getExpensesTotal(startOfDay(day), endOfDay(day));
          final gp = await _db.getGrossProfit(
              from: startOfDay(day), to: endOfDay(day));
          return ChartPoint(
              label: days[i], revenue: rev, expenses: exp, profit: gp - exp);
        }));

      case ReportPeriod.month:
        const wk = ['Wk 1', 'Wk 2', 'Wk 3', 'Wk 4'];
        return Future.wait(List.generate(4, (i) async {
          final wStart = DateTime(
              selectedMonth.value.year, selectedMonth.value.month, i * 7 + 1);
          final wEnd = DateTime(
              selectedMonth.value.year, selectedMonth.value.month, (i + 1) * 7);
          final rev =
              await _db.getTotalRevenue(from: wStart, to: endOfDay(wEnd));
          final exp = await _db.getExpensesTotal(wStart, endOfDay(wEnd));
          final gp =
              await _db.getGrossProfit(from: wStart, to: endOfDay(wEnd));
          return ChartPoint(
              label: wk[i], revenue: rev, expenses: exp, profit: gp - exp);
        }));

      case ReportPeriod.year:
        const ml = [
          'Jan',
          'Feb',
          'Mar',
          'Apr',
          'May',
          'Jun',
          'Jul',
          'Aug',
          'Sep',
          'Oct',
          'Nov',
          'Dec'
        ];
        return Future.wait(List.generate(12, (i) async {
          final mStart = DateTime(selectedYear.value, i + 1, 1);
          final mEnd = endOfMonth(mStart);
          final rev = await _db.getTotalRevenue(from: mStart, to: mEnd);
          final exp = await _db.getExpensesTotal(mStart, mEnd);
          final gp = await _db.getGrossProfit(from: mStart, to: mEnd);
          return ChartPoint(
              label: ml[i], revenue: rev, expenses: exp, profit: gp - exp);
        }));
    }
  }

  // ── Period nav ────────────────────────────────────────────────────────────

  /// Tapping "This Week / This Month / This Year" always goes to the
  /// CURRENT one, even if the arrows were used to look at an older month.
  void selectPeriod(ReportPeriod p) {
    final now = DateTime.now();
    if (p == ReportPeriod.month) {
      selectedMonth.value = DateTime(now.year, now.month);
    } else if (p == ReportPeriod.year) {
      selectedYear.value = now.year;
    }
    selectedPeriod.value = p;
    loadReport(); // also when the period did not change (re-tap = refresh)
  }

  void prevPeriod() {
    if (selectedPeriod.value == ReportPeriod.month) {
      final m = selectedMonth.value;
      selectedMonth.value = DateTime(
          m.month == 1 ? m.year - 1 : m.year, m.month == 1 ? 12 : m.month - 1);
    } else if (selectedPeriod.value == ReportPeriod.year) {
      selectedYear.value--;
    }
  }

  void nextPeriod() {
    if (selectedPeriod.value == ReportPeriod.month) {
      final m = selectedMonth.value;
      selectedMonth.value = DateTime(
          m.month == 12 ? m.year + 1 : m.year, m.month == 12 ? 1 : m.month + 1);
    } else if (selectedPeriod.value == ReportPeriod.year) {
      selectedYear.value++;
    }
  }

  String get periodLabel {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    switch (selectedPeriod.value) {
      case ReportPeriod.week:
        return 'Week of ${_from.day} ${months[_from.month - 1]}';
      case ReportPeriod.month:
        return '${months[selectedMonth.value.month - 1]} ${selectedMonth.value.year}';
      case ReportPeriod.year:
        return '${selectedYear.value}';
    }
  }

  String get obxPeriodLabel {
    selectedPeriod.value;
    selectedMonth.value;
    selectedYear.value;
    return periodLabel;
  }

  // Public customer accessor (used by view)
  CustomerModel? get customerCtrl => null; // not needed — use _overdueKata
}
