// lib/src/controllers/staff_controller.dart
//
// Employees, salary / advances, monthly bills and quick daily expenses.
// Every payment is also written as an EXPENSE, so Reports and the Expenses
// list always add up.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:posora/db/database_helper.dart';
import 'package:posora/db/daos.dart' show ExpenseDao;
import 'package:posora/db/staff_dao.dart';
import 'package:posora/db/user_dao.dart';
import 'package:posora/src/controllers/expense_controller.dart';
import 'package:posora/src/models/app_models.dart';
import 'package:posora/src/models/staff_models.dart';
import 'package:posora/src/models/user_model.dart';
import 'package:posora/utils/utils.dart';

const _monthNames = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
];

String monthLabel(DateTime d) => '${_monthNames[d.month - 1]} ${d.year}';

/// Where a bill stands this month.
enum BillState { paid, upcoming, dueSoon, overdue }

class BillStatus {
  final BillState state;
  final int days; // days until due (negative = overdue by)
  const BillStatus(this.state, this.days);
}

class StaffController extends GetxController {
  static StaffController ensure() => Get.isRegistered<StaffController>()
      ? Get.find<StaffController>()
      : Get.put(StaffController());

  final _dao = StaffDao.instance;
  StreamSubscription<String>? _sub;

  final employees = <Employee>[].obs;
  final payments = <StaffPayment>[].obs;
  final bills = <BillAccount>[].obs;
  final billPayments = <BillPayment>[].obs;
  final users = <AppUser>[].obs;
  final loading = false.obs;

  @override
  void onInit() {
    super.onInit();
    load();
    // another PC changed something
    _sub = DatabaseHelper.instance.onChange.listen((t) {
      if (t == 'employees' || t == 'bills') load();
    });
  }

  @override
  void onClose() {
    _sub?.cancel();
    super.onClose();
  }

  Future<void> load() async {
    loading.value = true;
    try {
      employees.assignAll(await _dao.employees());
      payments.assignAll(await _dao.payments());
      bills.assignAll(await _dao.bills());
      billPayments.assignAll(await _dao.billPayments());
      try {
        users.assignAll(await UserDao.instance.getAll());
      } catch (_) {}
    } catch (e) {
      debugPrint('[staff] load failed: $e');
    } finally {
      loading.value = false;
    }
  }

  // ── helpers ───────────────────────────────────────────────────────────────

  void _snack(String t, String m, {bool ok = true}) => Get.snackbar(t, m,
      backgroundColor:
          ok ? const Color(0xFF0D2E1F) : const Color(0xFF2A1A1A),
      colorText: ok ? const Color(0xFF00C896) : const Color(0xFFFF4D6A),
      duration: const Duration(seconds: 2));

  /// A payment is also an expense (so the Expenses list and Reports match).
  Future<String> _writeExpense({
    required String title,
    required double amount,
    required ExpenseCategory category,
    String description = '',
    String paidTo = '',
    String method = 'Cash',
  }) async {
    final now = DateTime.now();
    final e = ExpenseModel(
      id: newId(),
      title: title,
      description: description,
      category: category,
      amount: amount,
      date: now,
      paidTo: paidTo,
      paymentMethod: method,
      createdAt: now,
      updatedAt: now,
    );
    await ExpenseDao.instance.insert(e);
    DatabaseHelper.instance.notifyChange('expenses');
    _reloadExpenses();
    return e.id;
  }

  Future<void> _removeExpense(String id) async {
    if (id.isEmpty) return;
    await ExpenseDao.instance.delete(id);
    DatabaseHelper.instance.notifyChange('expenses');
    _reloadExpenses();
  }

  void _reloadExpenses() {
    if (Get.isRegistered<ExpenseController>()) {
      Get.find<ExpenseController>().load();
    }
  }

  // ═════════════════════════════════════════════════════════════════════════
  //  Quick daily expenses (tea, food ...)
  // ═════════════════════════════════════════════════════════════════════════

  Future<void> quickExpense(String title, double amount,
      {String note = '', String method = 'Cash'}) async {
    if (amount <= 0) return;
    await _writeExpense(
        title: title,
        amount: amount,
        category: ExpenseCategory.other,
        description: note,
        method: method);
    _snack('✅ Added', '$title · Rs ${amount.toStringAsFixed(0)}');
  }

  // ═════════════════════════════════════════════════════════════════════════
  //  Employees
  // ═════════════════════════════════════════════════════════════════════════

  Future<void> saveEmployee(Employee e) async {
    await _dao.saveEmployee(e);
    final i = employees.indexWhere((x) => x.id == e.id);
    if (i >= 0) {
      employees[i] = e;
    } else {
      employees.add(e);
    }
    employees.sort((a, b) {
      if (a.isActive != b.isActive) return a.isActive ? -1 : 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    employees.refresh();
    _snack('✅ Saved', e.name);
  }

  Future<void> deleteEmployee(Employee e) async {
    await _dao.deleteEmployee(e.id);
    employees.removeWhere((x) => x.id == e.id);
    payments.removeWhere((p) => p.employeeId == e.id);
    _snack('🗑 Deleted', '${e.name} removed (past expenses stay)', ok: false);
  }

  List<StaffPayment> paymentsOf(String employeeId) =>
      payments.where((p) => p.employeeId == employeeId).toList();

  /// Advances given and not yet taken off a salary.
  double advanceOutstanding(String employeeId) {
    double given = 0, back = 0;
    for (final p in payments.where((p) => p.employeeId == employeeId)) {
      if (p.isAdvance) given += p.amount;
      back += p.advanceRepaid;
    }
    final v = given - back;
    return v < 0 ? 0 : v;
  }

  StaffPayment? salaryFor(String employeeId, DateTime month) {
    final k = monthKey(month);
    return payments.firstWhereOrNull(
        (p) => p.employeeId == employeeId && p.isSalary && p.month == k);
  }

  /// His commission for a month: his sales × his percent (0 when no
  /// commission is set or no login is linked).
  Future<({double sales, double commission})> commissionFor(
      Employee e, DateTime month) async {
    if (e.commissionPct <= 0 || e.userId.isEmpty) {
      return (sales: 0.0, commission: 0.0);
    }
    final from = DateTime(month.year, month.month, 1);
    final to = DateTime(month.year, month.month + 1, 0, 23, 59, 59);
    final sales = await _dao.salesBy(e.userId, from, to);
    final c = (sales * e.commissionPct / 100);
    return (sales: sales, commission: c < 0 ? 0.0 : c.roundToDouble());
  }

  Future<bool> paySalary({
    required Employee emp,
    required DateTime month,
    required double base,
    double bonus = 0,
    double commission = 0,
    double advanceRepaid = 0,
    String note = '',
    String method = 'Cash',
  }) async {
    final net = base + bonus + commission - advanceRepaid;
    if (net < 0) {
      _snack('❌ Check the numbers',
          'The advance taken off is more than the salary.', ok: false);
      return false;
    }
    if (salaryFor(emp.id, month) != null) {
      _snack('⚠️ Already paid',
          '${emp.name} already has a salary for ${monthLabel(month)}.',
          ok: false);
      return false;
    }
    final parts = <String>[
      'Salary Rs ${base.toStringAsFixed(0)}',
      if (bonus > 0) 'Bonus Rs ${bonus.toStringAsFixed(0)}',
      if (commission > 0) 'Commission Rs ${commission.toStringAsFixed(0)}',
      if (advanceRepaid > 0)
        'Advance taken off Rs ${advanceRepaid.toStringAsFixed(0)}',
      if (note.isNotEmpty) note,
    ];
    final expId = net > 0
        ? await _writeExpense(
            title: 'Salary – ${emp.name} (${monthLabel(month)})',
            amount: net,
            category: ExpenseCategory.salary,
            description: parts.join(' · '),
            paidTo: emp.name,
            method: method)
        : '';
    final p = StaffPayment(
      id: newId(),
      employeeId: emp.id,
      kind: StaffPayment.kSalary,
      month: monthKey(month),
      base: base,
      bonus: bonus,
      commission: commission,
      advanceRepaid: advanceRepaid,
      amount: net,
      note: note,
      expenseId: expId,
      createdAt: DateTime.now(),
    );
    await _dao.savePayment(p);
    payments.insert(0, p);
    _snack('✅ Salary paid',
        '${emp.name} · Rs ${net.toStringAsFixed(0)} · ${monthLabel(month)}');
    return true;
  }

  Future<bool> giveAdvance({
    required Employee emp,
    required double amount,
    String note = '',
    String method = 'Cash',
  }) async {
    if (amount <= 0) return false;
    final expId = await _writeExpense(
        title: 'Advance – ${emp.name}',
        amount: amount,
        category: ExpenseCategory.salary,
        description: note.isEmpty ? 'Advance (taken off a later salary)' : note,
        paidTo: emp.name,
        method: method);
    final p = StaffPayment(
      id: newId(),
      employeeId: emp.id,
      kind: StaffPayment.kAdvance,
      amount: amount,
      note: note,
      expenseId: expId,
      createdAt: DateTime.now(),
    );
    await _dao.savePayment(p);
    payments.insert(0, p);
    _snack('✅ Advance given', '${emp.name} · Rs ${amount.toStringAsFixed(0)}');
    return true;
  }

  /// Removes a salary / advance record AND the expense it created.
  Future<void> deletePayment(StaffPayment p) async {
    await _removeExpense(p.expenseId);
    await _dao.deletePayment(p.id);
    payments.removeWhere((x) => x.id == p.id);
    _snack('🗑 Removed', 'Payment and its expense deleted', ok: false);
  }

  // ═════════════════════════════════════════════════════════════════════════
  //  Bills
  // ═════════════════════════════════════════════════════════════════════════

  Future<void> saveBill(BillAccount b) async {
    await _dao.saveBill(b);
    final i = bills.indexWhere((x) => x.id == b.id);
    if (i >= 0) {
      bills[i] = b;
    } else {
      bills.add(b);
    }
    bills.refresh();
    _snack('✅ Saved', b.name);
  }

  Future<void> deleteBill(BillAccount b) async {
    await _dao.deleteBill(b.id);
    bills.removeWhere((x) => x.id == b.id);
    billPayments.removeWhere((p) => p.billId == b.id);
    _snack('🗑 Deleted', '${b.name} removed (past expenses stay)', ok: false);
  }

  List<BillPayment> paymentsOfBill(String billId) =>
      billPayments.where((p) => p.billId == billId).toList();

  BillPayment? paidFor(String billId, DateTime month) {
    final k = monthKey(month);
    return billPayments
        .firstWhereOrNull((p) => p.billId == billId && p.month == k);
  }

  /// Paid / due soon (3 days) / overdue / upcoming — for the given month
  /// (default: this month).
  BillStatus statusOf(BillAccount b, [DateTime? month]) {
    final n = DateTime.now();
    final m = month ?? n;
    if (paidFor(b.id, m) != null) return const BillStatus(BillState.paid, 0);
    final lastDay = DateTime(m.year, m.month + 1, 0).day;
    final due = DateTime(m.year, m.month, b.dueDay.clamp(1, lastDay));
    final today = DateTime(n.year, n.month, n.day);
    final days = due.difference(today).inDays;
    if (days < 0) return BillStatus(BillState.overdue, days);
    if (days <= 3) return BillStatus(BillState.dueSoon, days);
    return BillStatus(BillState.upcoming, days);
  }

  /// Bills that need attention (overdue or due within 3 days).
  int get billsNeedingAttention => bills.where((b) {
        if (!b.isActive) return false;
        final s = statusOf(b).state;
        return s == BillState.overdue || s == BillState.dueSoon;
      }).length;

  Future<bool> payBill({
    required BillAccount bill,
    required DateTime month,
    required double amount,
    String method = 'Cash',
  }) async {
    if (amount <= 0) return false;
    if (paidFor(bill.id, month) != null) {
      _snack('⚠️ Already paid',
          '${bill.name} is already paid for ${monthLabel(month)}.',
          ok: false);
      return false;
    }
    final expId = await _writeExpense(
        title: '${bill.kind} – ${bill.name} (${monthLabel(month)})',
        amount: amount,
        category: ExpenseCategory.bill,
        description: bill.referenceNo.isEmpty
            ? ''
            : 'Reference ${bill.referenceNo}',
        paidTo: bill.provider,
        method: method);
    final p = BillPayment(
      id: newId(),
      billId: bill.id,
      month: monthKey(month),
      amount: amount,
      expenseId: expId,
      paidAt: DateTime.now(),
    );
    await _dao.saveBillPayment(p);
    billPayments.insert(0, p);
    _snack('✅ Bill paid',
        '${bill.name} · Rs ${amount.toStringAsFixed(0)} · ${monthLabel(month)}');
    return true;
  }

  Future<void> deleteBillPayment(BillPayment p) async {
    await _removeExpense(p.expenseId);
    await _dao.deleteBillPayment(p.id);
    billPayments.removeWhere((x) => x.id == p.id);
    _snack('🗑 Removed', 'Payment and its expense deleted', ok: false);
  }

  // ── PESCO ────────────────────────────────────────────────────────────────

  static final Uri pescoSite = Uri.parse('https://bill.pitc.com.pk/pescobill');
  static final Uri fallbackSite = Uri.parse('https://checkbills.pk/pesco-bill-check');

  /// Copies the reference number and opens the PESCO bill page, where it only
  /// has to be pasted (Ctrl+V). Posora does not read the page by itself.
  Future<void> openPescoBill(BillAccount b, {bool fallback = false}) async {
    if (b.referenceNo.trim().isNotEmpty) {
      await Clipboard.setData(ClipboardData(text: b.referenceNo.trim()));
    }
    final ok = await launchUrl(fallback ? fallbackSite : pescoSite,
        mode: LaunchMode.externalApplication);
    if (!ok) {
      _snack('❌ Could not open the browser',
          'Open ${fallback ? fallbackSite : pescoSite} yourself.',
          ok: false);
    } else if (b.referenceNo.trim().isNotEmpty) {
      _snack('📋 Reference copied',
          'Paste it (Ctrl+V) on the bill page: ${b.referenceNo.trim()}');
    }
  }
}
