import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:posora/src/controllers/expense_controller.dart';
import 'package:posora/src/controllers/staff_controller.dart';
import 'package:posora/src/views/expenses/staff_views.dart';
import 'package:posora/src/theme/ai_app_theme.dart';

// ═══════════════════════════════════════════════════════════════════════════════
//  ExpensesBody
// ═══════════════════════════════════════════════════════════════════════════════

class ExpensesScreen extends StatefulWidget {
  ExpensesScreen({super.key});

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  int _section = 0; // 0 expenses · 1 staff · 2 bills

  @override
  Widget build(BuildContext context) {
    // Controller already registered by AppShell
    Get.find<ExpenseController>();
    final staff = StaffController.ensure();

    return Container(
      color: C.bg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Toolbar(),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
            child: Obx(() {
              final n = staff.billsNeedingAttention;
              return Row(children: [
                _section_(0, '💰  Expenses', null),
                const SizedBox(width: 8),
                _section_(1, '👥  Staff & Salary', null),
                const SizedBox(width: 8),
                _section_(2, '🧾  Monthly Bills', n > 0 ? n : null),
              ]);
            }),
          ),
          if (_section == 0) ...[
            _SummaryRow(),
            const QuickExpenseBar(),
            _CategoryTabs(),
            Divider(color: C.cardBorder, height: 1),
            _TableHeader(),
            Divider(color: C.cardBorder, height: 1),
            Expanded(child: _ExpenseList()),
          ] else if (_section == 1)
            const Expanded(child: StaffTab())
          else
            const Expanded(child: BillsTab()),
        ],
      ),
    );
  }

  Widget _section_(int i, String label, int? badge) {
    final on = _section == i;
    return GestureDetector(
      onTap: () => setState(() => _section = i),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        decoration: BoxDecoration(
          color: on ? AppColors.primary : C.card,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: on ? AppColors.primary : C.cardBorder),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(label,
              style: TextStyle(
                  color: on ? Colors.white : C.text,
                  fontSize: 13,
                  fontWeight: FontWeight.w600)),
          if (badge != null) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                  color: AppColors.red,
                  borderRadius: BorderRadius.circular(10)),
              child: Text('$badge',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w800)),
            ),
          ],
        ]),
      ),
    );
  }
}

// ─── Toolbar ──────────────────────────────────────────────────────────────────

class _Toolbar extends StatelessWidget {
  static const _monthNames = [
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
    'Dec',
  ];

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<ExpenseController>();

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 12),
      child: Row(children: [
        // Month navigator
        Obx(() {
          final m = ctrl.selectedMonth.value;
          return Container(
            decoration: BoxDecoration(
              color: C.card,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: C.cardBorder),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              _navBtn(Icons.chevron_left_rounded, ctrl.prevMonth),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Text(
                  '${_monthNames[m.month - 1]} ${m.year}',
                  style: TextStyle(
                      color: C.text, fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
              _navBtn(Icons.chevron_right_rounded, ctrl.nextMonth),
            ]),
          );
        }),
        const SizedBox(width: 12),

        // Search
        SizedBox(
          width: 220,
          child: TextField(
            controller: ctrl.searchController,
            onChanged: (v) => ctrl.searchQuery.value = v,
            style: TextStyle(color: C.text, fontSize: 13),
            decoration: InputDecoration(
              hintText: 'Search expenses...',
              hintStyle: TextStyle(color: C.textMuted, fontSize: 13),
              prefixIcon:
                  Icon(Icons.search_rounded, color: C.textSub, size: 16),
              suffixIcon: Obx(() => ctrl.searchQuery.value.isNotEmpty
                  ? GestureDetector(
                      onTap: () {
                        ctrl.searchController.clear();
                        ctrl.searchQuery.value = '';
                      },
                      child:
                          Icon(Icons.close_rounded, color: C.textSub, size: 14))
                  : const SizedBox.shrink()),
              filled: true,
              fillColor: C.card,
              contentPadding: const EdgeInsets.symmetric(vertical: 10),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: C.cardBorder)),
              enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: C.cardBorder)),
              focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide:
                      const BorderSide(color: AppColors.primary, width: 1.5)),
            ),
          ),
        ),

        const Spacer(),

        GestureDetector(
          onTap: () => _showExpenseDialog(context),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Row(children: [
              Icon(Icons.add_rounded, color: Colors.white, size: 16),
              SizedBox(width: 7),
              Text('Add Expense',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _navBtn(IconData icon, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: 34,
          height: 38,
          child: Icon(icon, color: C.textSub, size: 18),
        ),
      );
}

// ─── Summary row ──────────────────────────────────────────────────────────────

class _SummaryRow extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<ExpenseController>();
    return Obx(() => Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 14),
          child: Row(children: [
            _SummaryCard(
              label: 'Total Expenses',
              value: 'Rs ${_fmt(ctrl.totalForMonth)}',
              sub: '${ctrl.filtered.length} entries',
              icon: Icons.account_balance_wallet_rounded,
              color: AppColors.red,
              isTotal: true,
            ),
            const SizedBox(width: 12),
            _SummaryCard(
              label: 'Salary',
              value:
                  'Rs ${_fmt(ctrl.totalForCategory(ExpenseCategory.salary))}',
              sub: '${ctrl.countForCategory(ExpenseCategory.salary)} entries',
              icon: Icons.person_rounded,
              color: ExpenseCategory.salary.color,
            ),
            const SizedBox(width: 12),
            _SummaryCard(
              label: 'Bills',
              value: 'Rs ${_fmt(ctrl.totalForCategory(ExpenseCategory.bill))}',
              sub: '${ctrl.countForCategory(ExpenseCategory.bill)} entries',
              icon: Icons.receipt_long_rounded,
              color: ExpenseCategory.bill.color,
            ),
            const SizedBox(width: 12),
            _SummaryCard(
              label: 'Other',
              value: 'Rs ${_fmt(ctrl.totalForCategory(ExpenseCategory.other))}',
              sub: '${ctrl.countForCategory(ExpenseCategory.other)} entries',
              icon: Icons.category_rounded,
              color: ExpenseCategory.other.color,
            ),
          ]),
        ));
  }
}

class _SummaryCard extends StatelessWidget {
  final String label;
  final String value;
  final String sub;
  final IconData icon;
  final Color color;
  final bool isTotal;

  _SummaryCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.sub = '',
    this.isTotal = false,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isTotal ? color.withOpacity(0.08) : C.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isTotal ? color.withOpacity(0.3) : C.cardBorder,
            width: isTotal ? 1.5 : 1,
          ),
        ),
        child: Row(children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: TextStyle(color: C.textSub, fontSize: 11)),
              const SizedBox(height: 3),
              Text(value,
                  style: TextStyle(
                      color: isTotal ? color : C.text,
                      fontSize: 16,
                      fontWeight: FontWeight.w800)),
              if (sub.isNotEmpty)
                Text(sub, style: TextStyle(color: C.textMuted, fontSize: 10)),
            ]),
          ),
        ]),
      ),
    );
  }
}

// ─── Category tabs ────────────────────────────────────────────────────────────

class _CategoryTabs extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<ExpenseController>();
    return Obx(() => Padding(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 0),
          child: Row(children: [
            _tab(ctrl, null, 'All', Icons.list_rounded),
            const SizedBox(width: 6),
            _tab(ctrl, ExpenseCategory.salary, 'Salary', Icons.person_rounded),
            const SizedBox(width: 6),
            _tab(ctrl, ExpenseCategory.bill, 'Bills',
                Icons.receipt_long_rounded),
            const SizedBox(width: 6),
            _tab(ctrl, ExpenseCategory.other, 'Other', Icons.category_rounded),
          ]),
        ));
  }

  Widget _tab(ExpenseController ctrl, ExpenseCategory? cat, String label,
      IconData icon) {
    final isActive = ctrl.selectedCategory.value == cat;
    final color = cat?.color ?? AppColors.primary;
    return GestureDetector(
      onTap: () => ctrl.selectedCategory.value = cat,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isActive ? color.withOpacity(0.12) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isActive ? color.withOpacity(0.5) : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, color: isActive ? color : C.textSub),
          const SizedBox(width: 6),
          Text(label,
              style: TextStyle(
                  color: isActive ? color : C.textSub,
                  fontSize: 12,
                  fontWeight: isActive ? FontWeight.w700 : FontWeight.w400)),
        ]),
      ),
    );
  }
}

// ─── Table header ─────────────────────────────────────────────────────────────

class _TableHeader extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 9),
      color: C.card.withOpacity(0.45),
      child: Row(children: [
        const SizedBox(width: 12), // dot
        _h('Title', flex: 4),
        _h('Category', flex: 2),
        _h('Paid To', flex: 3),
        _h('Date', flex: 2),
        _h('Recurrence', flex: 2),
        _h('Method', flex: 2),
        _h('Amount', flex: 2),
        _h('Status', flex: 2),
        const SizedBox(width: 68),
      ]),
    );
  }

  Widget _h(String label, {int flex = 1}) => Expanded(
        flex: flex,
        child: Text(label,
            style: TextStyle(
                color: C.textSub, fontSize: 11, fontWeight: FontWeight.w600)),
      );
}

// ─── Expense list ─────────────────────────────────────────────────────────────

class _ExpenseList extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<ExpenseController>();
    return Obx(() {
      final list = ctrl.filtered;
      if (list.isEmpty) {
        return Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('🧾', style: TextStyle(fontSize: 44)),
            const SizedBox(height: 12),
            Text('No expenses found',
                style: TextStyle(
                    color: C.text, fontSize: 15, fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text('Add an expense using the button above',
                style: TextStyle(color: C.textSub, fontSize: 12)),
          ]),
        );
      }
      return ListView.separated(
        itemCount: list.length,
        separatorBuilder: (_, __) => Divider(color: C.cardBorder, height: 1),
        itemBuilder: (_, i) => _ExpenseRow(expense: list[i]),
      );
    });
  }
}

// ─── Expense row ──────────────────────────────────────────────────────────────

class _ExpenseRow extends StatefulWidget {
  final ExpenseModel expense;
  const _ExpenseRow({required this.expense});

  @override
  State<_ExpenseRow> createState() => _ExpenseRowState();
}

class _ExpenseRowState extends State<_ExpenseRow> {
  bool _hovered = false;

  static const _months = [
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
    'Dec',
  ];

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<ExpenseController>();
    final e = widget.expense;
    final cat = e.category;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 100),
        color:
            _hovered ? AppColors.primary.withOpacity(0.03) : Colors.transparent,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 13),
        child: Row(children: [
          // Category dot
          Container(
            width: 8,
            height: 8,
            margin: const EdgeInsets.only(right: 4),
            decoration: BoxDecoration(color: cat.color, shape: BoxShape.circle),
          ),

          // Title + desc
          Expanded(
              flex: 4,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(e.title,
                      style: TextStyle(
                          color: e.isPaid ? C.text : C.textSub,
                          fontSize: 13,
                          fontWeight: FontWeight.w600),
                      overflow: TextOverflow.ellipsis),
                  if (e.description.isNotEmpty)
                    Text(e.description,
                        style: TextStyle(color: C.textMuted, fontSize: 11),
                        overflow: TextOverflow.ellipsis),
                ],
              )),

          // Category
          Expanded(
              flex: 2,
              child: Row(children: [
                Text(cat.emoji, style: const TextStyle(fontSize: 13)),
                const SizedBox(width: 6),
                Text(cat.label,
                    style: TextStyle(
                        color: cat.color,
                        fontSize: 12,
                        fontWeight: FontWeight.w600)),
              ])),

          // Paid to
          Expanded(
              flex: 3,
              child: Text(e.paidTo.isNotEmpty ? e.paidTo : '—',
                  style: TextStyle(color: C.textSub, fontSize: 12),
                  overflow: TextOverflow.ellipsis)),

          // Date
          Expanded(
              flex: 2,
              child: Text('${e.date.day} ${_months[e.date.month - 1]}',
                  style: TextStyle(color: C.textSub, fontSize: 12))),

          // Recurrence
          Expanded(
              flex: 2,
              child: e.recurrence != Recurrence.none
                  ? Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.repeat_rounded,
                          size: 12, color: AppColors.primary.withOpacity(0.7)),
                      const SizedBox(width: 4),
                      Text(e.recurrence.label,
                          style: const TextStyle(
                              color: AppColors.primary,
                              fontSize: 11,
                              fontWeight: FontWeight.w500)),
                    ])
                  : Text('One-time',
                      style: TextStyle(color: C.textMuted, fontSize: 12))),

          // Method
          Expanded(
              flex: 2,
              child: Text(e.paymentMethod,
                  style: TextStyle(color: C.textSub, fontSize: 12))),

          // Amount
          Expanded(
              flex: 2,
              child: Text('Rs ${_fmt(e.amount)}',
                  style: TextStyle(
                      color: C.text,
                      fontSize: 13,
                      fontWeight: FontWeight.w700))),

          // Status toggle
          Expanded(
              flex: 2,
              child: GestureDetector(
                onTap: () => ctrl.togglePaid(e.id),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: e.isPaid
                        ? AppColors.green.withOpacity(0.1)
                        : AppColors.orange.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                            color:
                                e.isPaid ? AppColors.green : AppColors.orange,
                            shape: BoxShape.circle)),
                    const SizedBox(width: 5),
                    Text(e.isPaid ? 'Paid' : 'Pending',
                        style: TextStyle(
                            color:
                                e.isPaid ? AppColors.green : AppColors.orange,
                            fontSize: 11,
                            fontWeight: FontWeight.w600)),
                  ]),
                ),
              )),

          // Actions
          SizedBox(
            width: 68,
            child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              _iconBtn(Icons.edit_rounded, AppColors.primary,
                  () => _showExpenseDialog(context, expense: e)),
              const SizedBox(width: 5),
              _iconBtn(Icons.delete_outline_rounded, AppColors.red,
                  () => _confirmDelete(context, ctrl, e)),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _iconBtn(IconData icon, Color color, VoidCallback onTap) =>
      GestureDetector(
        onTap: onTap,
        child: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(7)),
          child: Icon(icon, size: 14, color: color),
        ),
      );

  void _confirmDelete(
      BuildContext ctx, ExpenseController ctrl, ExpenseModel e) {
    showDialog(
      context: ctx,
      builder: (_) => AlertDialog(
        backgroundColor: C.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Text('Delete Expense?',
            style: TextStyle(color: C.text, fontWeight: FontWeight.w700)),
        content: Text('Remove "${e.title}" (Rs ${_fmt(e.amount)}) permanently?',
            style: TextStyle(color: C.textSub, fontSize: 13)),
        actions: [
          TextButton(
              onPressed: () => Get.back(),
              child: Text('Cancel', style: TextStyle(color: C.textSub))),
          GestureDetector(
            onTap: () {
              ctrl.deleteExpense(e.id);
              Get.back();
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                  color: AppColors.red.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.red.withOpacity(0.4))),
              child: const Text('Delete',
                  style: TextStyle(
                      color: AppColors.red, fontWeight: FontWeight.w600)),
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  Add / Edit dialog
// ═══════════════════════════════════════════════════════════════════════════════

void _showExpenseDialog(BuildContext context, {ExpenseModel? expense}) {
  showDialog(
    context: context,
    builder: (_) => _ExpenseDialog(expense: expense),
  );
}

class _ExpenseDialog extends StatefulWidget {
  final ExpenseModel? expense;
  const _ExpenseDialog({this.expense});

  @override
  State<_ExpenseDialog> createState() => _ExpenseDialogState();
}

class _ExpenseDialogState extends State<_ExpenseDialog> {
  final ctrl = Get.find<ExpenseController>();

  late final TextEditingController _titleCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _amountCtrl;
  late final TextEditingController _paidToCtrl;

  late ExpenseCategory _category;
  late Recurrence _recurrence;
  late String _paymentMethod;
  late bool _isPaid;
  late DateTime _date;

  bool get _isEditing => widget.expense != null;

  static const _methods = [
    'Cash',
    'EasyPaisa',
    'JazzCash',
    'Card',
    'Bank Transfer',
    'Online'
  ];

  @override
  void initState() {
    super.initState();
    final e = widget.expense;
    _titleCtrl = TextEditingController(text: e?.title ?? '');
    _descCtrl = TextEditingController(text: e?.description ?? '');
    _amountCtrl = TextEditingController(
        text: e != null ? e.amount.toStringAsFixed(0) : '');
    _paidToCtrl = TextEditingController(text: e?.paidTo ?? '');
    _category = e?.category ?? ExpenseCategory.salary;
    _recurrence = e?.recurrence ?? Recurrence.none;
    _paymentMethod = e?.paymentMethod ?? 'Cash';
    _isPaid = e?.isPaid ?? true;
    _date = e?.date ?? DateTime.now();
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _amountCtrl.dispose();
    _paidToCtrl.dispose();
    super.dispose();
  }

  void _save() {
    if (_titleCtrl.text.trim().isEmpty) {
      Get.snackbar('Required', 'Title cannot be empty',
          backgroundColor: C.card, colorText: AppColors.red);
      return;
    }
    final amount = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    if (amount <= 0) {
      Get.snackbar('Required', 'Enter a valid amount',
          backgroundColor: C.card, colorText: AppColors.red);
      return;
    }

    final now = DateTime.now();
    final saved = ExpenseModel(
      id: _isEditing ? widget.expense!.id : ctrl.generateId(),
      title: _titleCtrl.text.trim(),
      description: _descCtrl.text.trim(),
      category: _category,
      amount: amount,
      date: _date,
      recurrence: _recurrence,
      paidTo: _paidToCtrl.text.trim(),
      paymentMethod: _paymentMethod,
      isPaid: _isPaid,
      createdAt: widget.expense?.createdAt ?? now,
      updatedAt: now,
    );

    // ✅ use saveExpense (not update) to avoid GetxController.update() conflict
    if (_isEditing) {
      ctrl.saveExpense(saved);
    } else {
      ctrl.addExpense(saved);
    }
    Get.back();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      builder: (ctx, child) => Theme(
        data: ThemeData.dark().copyWith(
          colorScheme:
              ColorScheme.dark(primary: AppColors.primary, surface: C.card),
          dialogTheme: DialogThemeData(backgroundColor: C.card),
        ),
        child: child!,
      ),
    );
    if (picked != null) setState(() => _date = picked);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        width: 500,
        constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.88),
        decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: C.cardBorder),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          // Header
          Container(
            padding: const EdgeInsets.fromLTRB(20, 18, 16, 16),
            decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: C.cardBorder))),
            child: Row(children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                    color: _category.color.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(10)),
                child: Center(
                    child: Text(_category.emoji,
                        style: const TextStyle(fontSize: 18))),
              ),
              const SizedBox(width: 10),
              Text(_isEditing ? 'Edit Expense' : 'Add Expense',
                  style: TextStyle(
                      color: C.text,
                      fontSize: 16,
                      fontWeight: FontWeight.w700)),
              const Spacer(),
              GestureDetector(
                  onTap: () => Get.back(),
                  child: Icon(Icons.close_rounded, color: C.textSub, size: 20)),
            ]),
          ),

          // Body
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Category picker
                    _label('Category'),
                    const SizedBox(height: 8),
                    Row(
                        children: ExpenseCategory.values.map((cat) {
                      final isSel = _category == cat;
                      return Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _category = cat),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 150),
                            margin: const EdgeInsets.only(right: 8),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            decoration: BoxDecoration(
                              color: isSel ? cat.color.withOpacity(0.12) : C.bg,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isSel ? cat.color : C.cardBorder,
                                width: isSel ? 1.5 : 1,
                              ),
                            ),
                            child: Column(children: [
                              Text(cat.emoji,
                                  style: const TextStyle(fontSize: 20)),
                              const SizedBox(height: 4),
                              Text(cat.label,
                                  style: TextStyle(
                                      color: isSel ? cat.color : C.textSub,
                                      fontSize: 12,
                                      fontWeight: isSel
                                          ? FontWeight.w700
                                          : FontWeight.w400)),
                            ]),
                          ),
                        ),
                      );
                    }).toList()),
                    const SizedBox(height: 16),

                    // Title + Amount
                    Row(children: [
                      Expanded(
                          flex: 3,
                          child: _field('Title *', _titleCtrl,
                              hint: _category == ExpenseCategory.salary
                                  ? 'e.g. Ahmad (Cashier)'
                                  : _category == ExpenseCategory.bill
                                      ? 'e.g. Electricity Bill'
                                      : 'e.g. Packaging Material')),
                      const SizedBox(width: 12),
                      Expanded(
                          flex: 2,
                          child: _field('Amount (Rs) *', _amountCtrl,
                              hint: '0',
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              formatters: [
                                FilteringTextInputFormatter.allow(
                                    RegExp(r'[\d.]'))
                              ])),
                    ]),
                    const SizedBox(height: 14),

                    // Paid to + Date
                    Row(children: [
                      Expanded(
                        child: _field(
                          _category == ExpenseCategory.salary
                              ? 'Employee Name'
                              : 'Paid To (optional)',
                          _paidToCtrl,
                          hint: _category == ExpenseCategory.salary
                              ? 'e.g. Ahmad Raza'
                              : 'e.g. KESC, Vendor',
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _label('Date'),
                              const SizedBox(height: 5),
                              GestureDetector(
                                onTap: _pickDate,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 11),
                                  decoration: BoxDecoration(
                                    color: C.bg,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: C.cardBorder),
                                  ),
                                  child: Row(children: [
                                    Icon(Icons.calendar_today_rounded,
                                        size: 14, color: C.textSub),
                                    const SizedBox(width: 8),
                                    Text(_dateFmt(_date),
                                        style: TextStyle(
                                            color: C.text, fontSize: 13)),
                                  ]),
                                ),
                              ),
                            ]),
                      ),
                    ]),
                    const SizedBox(height: 14),

                    // Description
                    _field('Description (optional)', _descCtrl,
                        hint: 'Add a note...'),
                    const SizedBox(height: 14),

                    // Recurrence + Method
                    Row(children: [
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            _label('Recurrence'),
                            const SizedBox(height: 5),
                            _dropdown(
                              value: _recurrence.label,
                              items: Recurrence.values
                                  .map((r) => r.label)
                                  .toList(),
                              onChanged: (v) => setState(() {
                                _recurrence = Recurrence.values
                                    .firstWhere((r) => r.label == v);
                              }),
                            ),
                          ])),
                      const SizedBox(width: 12),
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            _label('Payment Method'),
                            const SizedBox(height: 5),
                            _dropdown(
                              value: _paymentMethod,
                              items: _methods,
                              onChanged: (v) =>
                                  setState(() => _paymentMethod = v!),
                            ),
                          ])),
                    ]),
                    const SizedBox(height: 14),

                    // Paid toggle
                    GestureDetector(
                      onTap: () => setState(() => _isPaid = !_isPaid),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 11),
                        decoration: BoxDecoration(
                          color: C.bg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: C.cardBorder),
                        ),
                        child: Row(children: [
                          Icon(
                            _isPaid
                                ? Icons.check_circle_rounded
                                : Icons.pending_rounded,
                            size: 16,
                            color: _isPaid ? AppColors.green : AppColors.orange,
                          ),
                          const SizedBox(width: 10),
                          Text('Mark as Paid',
                              style: TextStyle(
                                  color: C.text,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500)),
                          const Spacer(),
                          Switch(
                            value: _isPaid,
                            onChanged: (v) => setState(() => _isPaid = v),
                            activeColor: AppColors.green,
                            inactiveTrackColor: C.cardBorder,
                          ),
                        ]),
                      ),
                    ),
                  ]),
            ),
          ),

          // Footer
          Container(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            decoration: BoxDecoration(
                border: Border(top: BorderSide(color: C.cardBorder))),
            child: Row(children: [
              if (_isEditing) ...[
                GestureDetector(
                  onTap: () {
                    ctrl.deleteExpense(widget.expense!.id);
                    Get.back();
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    margin: const EdgeInsets.only(right: 10),
                    decoration: BoxDecoration(
                      color: AppColors.red.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.red.withOpacity(0.3)),
                    ),
                    child: Row(children: [
                      const Icon(Icons.delete_outline_rounded,
                          color: AppColors.red, size: 15),
                      const SizedBox(width: 6),
                      const Text('Delete',
                          style: TextStyle(
                              color: AppColors.red,
                              fontWeight: FontWeight.w600,
                              fontSize: 13)),
                    ]),
                  ),
                ),
              ],
              Expanded(
                child: GestureDetector(
                  onTap: _save,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(10)),
                    child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.check_rounded,
                              color: Colors.white, size: 16),
                          const SizedBox(width: 7),
                          Text(_isEditing ? 'Save Changes' : 'Add Expense',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14)),
                        ]),
                  ),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _label(String t) => Text(t,
      style: TextStyle(
          color: C.textSub, fontSize: 11, fontWeight: FontWeight.w600));

  Widget _field(
    String label,
    TextEditingController controller, {
    String hint = '',
    TextInputType keyboardType = TextInputType.text,
    List<TextInputFormatter>? formatters,
  }) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _label(label),
        const SizedBox(height: 5),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          inputFormatters: formatters,
          style: TextStyle(color: C.text, fontSize: 13),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: C.textMuted, fontSize: 13),
            filled: true,
            fillColor: C.bg,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: C.cardBorder)),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: C.cardBorder)),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide:
                    const BorderSide(color: AppColors.primary, width: 1.5)),
          ),
        ),
      ]);

  Widget _dropdown({
    required String value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
  }) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: C.bg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: C.cardBorder),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: value,
            isExpanded: true,
            dropdownColor: C.card,
            style: TextStyle(color: C.text, fontSize: 13),
            items: items
                .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                .toList(),
            onChanged: onChanged,
          ),
        ),
      );

  String _dateFmt(DateTime d) {
    const m = [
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
    return '${d.day} ${m[d.month - 1]} ${d.year}';
  }
}

// ─── Helper ───────────────────────────────────────────────────────────────────

String _fmt(double v) {
  if (v >= 1000) {
    return '${v ~/ 1000},${(v % 1000).toStringAsFixed(0).padLeft(3, '0')}';
  }
  return v.toStringAsFixed(0);
}
