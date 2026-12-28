import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:posora/db/database_services.dart';

import 'package:posora/src/models/app_models.dart';
import 'package:posora/utils/utils.dart';

export 'package:posora/src/models/app_models.dart'
    show
        ExpenseModel,
        ExpenseCategory,
        ExpenseCategoryX,
        Recurrence,
        RecurrenceX;

class ExpenseController extends GetxController {
  final _db = DatabaseService.instance;

  final expenses = <ExpenseModel>[].obs;
  final selectedCategory = Rxn<ExpenseCategory>();
  final searchQuery = ''.obs;
  final selectedMonth = DateTime(DateTime.now().year, DateTime.now().month).obs;
  final isLoading = false.obs;

  final searchController = TextEditingController();

  @override
  void onInit() {
    super.onInit();
    load();
  }

  Future<void> load() async {
    isLoading.value = true;
    try {
      final list = await _db.getExpenses();
      expenses.assignAll(list);
    } finally {
      isLoading.value = false;
    }
  }

  List<ExpenseModel> get filtered {
    var list = expenses
        .toList()
        .where((e) =>
            e.date.year == selectedMonth.value.year &&
            e.date.month == selectedMonth.value.month)
        .toList();
    if (selectedCategory.value != null)
      list = list.where((e) => e.category == selectedCategory.value).toList();
    if (searchQuery.value.isNotEmpty) {
      final q = searchQuery.value.toLowerCase();
      list = list
          .where((e) =>
              e.title.toLowerCase().contains(q) ||
              e.paidTo.toLowerCase().contains(q))
          .toList();
    }
    list.sort((a, b) => b.date.compareTo(a.date));
    return list;
  }

  double get totalForMonth => expenses
      .where((e) =>
          e.date.year == selectedMonth.value.year &&
          e.date.month == selectedMonth.value.month)
      .fold(0.0, (s, e) => s + e.amount);

  double totalForCategory(ExpenseCategory cat) => expenses
      .where((e) =>
          e.category == cat &&
          e.date.year == selectedMonth.value.year &&
          e.date.month == selectedMonth.value.month)
      .fold(0.0, (s, e) => s + e.amount);

  int countForCategory(ExpenseCategory cat) => expenses
      .where((e) =>
          e.category == cat &&
          e.date.year == selectedMonth.value.year &&
          e.date.month == selectedMonth.value.month)
      .length;

  Future<void> addExpense(ExpenseModel e) async {
    await _db.saveExpense(e);
    expenses.insert(0, e);
    _snack('✅ Added', '"${e.title}" recorded', const Color(0xFF0D2E1F),
        const Color(0xFF00C896));
  }

  Future<void> saveExpense(ExpenseModel updated) async {
    await _db.updateExpense(updated);
    final idx = expenses.indexWhere((e) => e.id == updated.id);
    if (idx != -1) {
      expenses[idx] = updated;
      expenses.refresh();
    }
    _snack('✅ Saved', '"${updated.title}" updated', const Color(0xFF0D2E1F),
        const Color(0xFF00C896));
  }

  Future<void> deleteExpense(String id) async {
    final title = expenses.firstWhereOrNull((e) => e.id == id)?.title ?? '';
    await _db.deleteExpense(id);
    expenses.removeWhere((e) => e.id == id);
    _snack('🗑 Deleted', '"$title" removed', const Color(0xFF2A1A1A),
        const Color(0xFFFF4D6A));
  }

  Future<void> togglePaid(String id) async {
    final idx = expenses.indexWhere((e) => e.id == id);
    if (idx == -1) return;
    final updated = expenses[idx].copyWith(isPaid: !expenses[idx].isPaid);
    await _db.updateExpense(updated);
    expenses[idx] = updated;
    expenses.refresh();
  }

  void prevMonth() {
    final m = selectedMonth.value;
    selectedMonth.value = DateTime(
        m.month == 1 ? m.year - 1 : m.year, m.month == 1 ? 12 : m.month - 1);
  }

  void nextMonth() {
    final m = selectedMonth.value;
    selectedMonth.value = DateTime(
        m.month == 12 ? m.year + 1 : m.year, m.month == 12 ? 1 : m.month + 1);
  }

  String generateId() => newId();

  void _snack(String t, String m, Color bg, Color fg) => Get.snackbar(t, m,
      backgroundColor: bg, colorText: fg, duration: const Duration(seconds: 2));

  @override
  void onClose() {
    searchController.dispose();
    super.onClose();
  }
}
