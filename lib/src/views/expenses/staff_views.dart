// lib/src/views/expenses/staff_views.dart
//
// Expenses → Staff tab (employees, salary, advances), Bills tab (electricity
// with PESCO reference numbers, gas, rent ...) and the quick tea/food buttons.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import 'package:posora/src/controllers/expense_controller.dart';
import 'package:posora/src/controllers/staff_controller.dart';
import 'package:posora/src/models/staff_models.dart';
import 'package:posora/src/theme/ai_app_theme.dart';
import 'package:posora/utils/utils.dart';

// ─── small shared helpers ─────────────────────────────────────────────────────

String _rs(double v) {
  final neg = v < 0;
  final s = v.abs().toStringAsFixed(0);
  final b = StringBuffer();
  for (int i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return '${neg ? '-' : ''}Rs $b';
}

String _date(DateTime d) {
  const m = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];
  return '${d.day} ${m[d.month - 1]} ${d.year}';
}

double _num(TextEditingController c) =>
    double.tryParse(c.text.trim().replaceAll(',', '')) ?? 0;

InputDecoration _deco(String hint) => InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: C.textMuted, fontSize: 13),
      filled: true,
      fillColor: C.bg,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: C.cardBorder)),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: C.cardBorder)),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.5)),
    );

Widget _lbl(String t) => Padding(
      padding: const EdgeInsets.only(bottom: 5, top: 12),
      child: Text(t,
          style: TextStyle(
              color: C.textSub, fontSize: 11, fontWeight: FontWeight.w600)),
    );

/// One text box. [next] = Enter moves on; [done] = Enter on the last box.
Widget _tf(
  TextEditingController c,
  String hint, {
  bool number = false,
  bool digitsOnly = false,
  int? maxLen,
  bool autofocus = false,
  VoidCallback? done,
  FocusNode? focus,
  int maxLines = 1,
  ValueChanged<String>? onChanged,
}) =>
    TextField(
      controller: c,
      focusNode: focus,
      autofocus: autofocus,
      maxLines: maxLines,
      onChanged: onChanged,
      keyboardType: number || digitsOnly
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      inputFormatters: [
        if (number) FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
        if (digitsOnly) FilteringTextInputFormatter.digitsOnly,
        if (maxLen != null) LengthLimitingTextInputFormatter(maxLen),
      ],
      textInputAction:
          done != null ? TextInputAction.done : TextInputAction.next,
      onEditingComplete: done,
      style: TextStyle(color: C.text, fontSize: 13),
      decoration: _deco(hint),
    );

Widget _drop(String value, List<String> items, ValueChanged<String?> onChanged,
        {Map<String, String>? labels}) =>
    Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
          color: C.bg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: C.cardBorder)),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: items.contains(value) ? value : items.first,
          isExpanded: true,
          dropdownColor: C.card,
          style: TextStyle(color: C.text, fontSize: 13),
          items: items
              .map((s) =>
                  DropdownMenuItem(value: s, child: Text(labels?[s] ?? s)))
              .toList(),
          onChanged: onChanged,
        ),
      ),
    );

const _methods = ['Cash', 'EasyPaisa', 'JazzCash', 'Bank Transfer', 'Online'];

/// Dialog frame: header, scrollable body, Cancel + main button.
class _Dlg extends StatelessWidget {
  final String title;
  final String emoji;
  final Widget body;
  final String okLabel;
  final VoidCallback onOk;
  final double width;
  const _Dlg({
    required this.title,
    required this.emoji,
    required this.body,
    required this.okLabel,
    required this.onOk,
    this.width = 460,
  });

  @override
  Widget build(BuildContext context) {
    return Focus(
      onKeyEvent: (n, e) {
        if (e is KeyDownEvent && e.logicalKey == LogicalKeyboardKey.escape) {
          Get.back();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          width: width,
          constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.88),
          decoration: BoxDecoration(
              color: C.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: C.cardBorder)),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              padding: const EdgeInsets.fromLTRB(20, 16, 16, 14),
              decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: C.cardBorder))),
              child: Row(children: [
                Text(emoji, style: const TextStyle(fontSize: 20)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(title,
                      style: TextStyle(
                          color: C.text,
                          fontSize: 16,
                          fontWeight: FontWeight.w700)),
                ),
                GestureDetector(
                    onTap: () => Get.back(),
                    child:
                        Icon(Icons.close_rounded, color: C.textSub, size: 20)),
              ]),
            ),
            Flexible(
              child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                  child: body),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(children: [
                Expanded(
                    child: _Btn('Cancel', null, C.textSub, () => Get.back(),
                        filled: false)),
                const SizedBox(width: 10),
                Expanded(
                    flex: 2,
                    child: _Btn(okLabel, Icons.check_rounded,
                        AppColors.primary, onOk)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Btn extends StatelessWidget {
  final String label;
  final IconData? icon;
  final Color color;
  final VoidCallback onTap;
  final bool filled;
  final bool small;
  const _Btn(this.label, this.icon, this.color, this.onTap,
      {this.filled = true, this.small = false});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(
            horizontal: small ? 11 : 14, vertical: small ? 7 : 11),
        decoration: BoxDecoration(
          color: filled ? color : color.withOpacity(0.10),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: filled ? color : color.withOpacity(0.35)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
          if (icon != null) ...[
            Icon(icon, size: small ? 13 : 15,
                color: filled ? Colors.white : color),
            const SizedBox(width: 6),
          ],
          Text(label,
              style: TextStyle(
                  color: filled ? Colors.white : color,
                  fontSize: small ? 11.5 : 13,
                  fontWeight: FontWeight.w600)),
        ]),
      ),
    );
  }
}

Widget _pill(String t, Color c) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
          color: c.withOpacity(0.13), borderRadius: BorderRadius.circular(20)),
      child: Text(t,
          style:
              TextStyle(color: c, fontSize: 11, fontWeight: FontWeight.w700)),
    );

Widget _card(Widget child) => Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: C.cardBorder)),
      child: child,
    );

void _err(String m) => Get.snackbar('Required', m,
    backgroundColor: C.card, colorText: AppColors.red);

Future<bool> _confirm(String title, String msg) async {
  final r = await Get.dialog<bool>(AlertDialog(
    backgroundColor: C.card,
    title: Text(title, style: TextStyle(color: C.text, fontSize: 16)),
    content: Text(msg, style: TextStyle(color: C.textSub, fontSize: 13)),
    actions: [
      TextButton(
          onPressed: () => Get.back(result: false),
          child: Text('Cancel', style: TextStyle(color: C.textSub))),
      TextButton(
          onPressed: () => Get.back(result: true),
          child: const Text('Delete',
              style: TextStyle(color: AppColors.red))),
    ],
  ));
  return r == true;
}

// ═══════════════════════════════════════════════════════════════════════════════
//  Quick daily expenses (tea, food ...)
// ═══════════════════════════════════════════════════════════════════════════════

class QuickExpenseBar extends StatelessWidget {
  const QuickExpenseBar({super.key});

  static const _items = [
    ('☕', 'Tea'),
    ('🍽', 'Food'),
    ('🧹', 'Cleaning'),
    ('🚕', 'Transport'),
    ('📦', 'Other'),
  ];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
      child: Row(children: [
        Text('Quick add:',
            style: TextStyle(
                color: C.textSub, fontSize: 12, fontWeight: FontWeight.w600)),
        const SizedBox(width: 10),
        for (final it in _items) ...[
          GestureDetector(
            onTap: () => Get.dialog(_QuickDialog(emoji: it.$1, title: it.$2)),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                  color: C.card,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: C.cardBorder)),
              child: Text('${it.$1}  ${it.$2}',
                  style: TextStyle(color: C.text, fontSize: 12.5)),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ]),
    );
  }
}

class _QuickDialog extends StatefulWidget {
  final String emoji;
  final String title;
  const _QuickDialog({required this.emoji, required this.title});
  @override
  State<_QuickDialog> createState() => _QuickDialogState();
}

class _QuickDialogState extends State<_QuickDialog> {
  final _amount = TextEditingController();
  final _note = TextEditingController();
  String _method = 'Cash';

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final a = _num(_amount);
    if (a <= 0) return _err('Enter the amount');
    Get.back();
    await StaffController.ensure().quickExpense(widget.title, a,
        note: _note.text.trim(), method: _method);
  }

  @override
  Widget build(BuildContext context) => _Dlg(
        title: widget.title,
        emoji: widget.emoji,
        width: 380,
        okLabel: 'Add expense',
        onOk: _save,
        body: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _lbl('Amount (Rs)'),
          _tf(_amount, 'e.g. 300', number: true, autofocus: true),
          _lbl('Note (optional)'),
          _tf(_note, 'e.g. lunch for 3 people', done: _save),
          _lbl('Paid by'),
          _drop(_method, _methods, (v) => setState(() => _method = v!)),
          const SizedBox(height: 8),
        ]),
      );
}

// ═══════════════════════════════════════════════════════════════════════════════
//  Staff tab
// ═══════════════════════════════════════════════════════════════════════════════

class StaffTab extends StatelessWidget {
  const StaffTab({super.key});

  @override
  Widget build(BuildContext context) {
    final sc = StaffController.ensure();
    final ec = Get.find<ExpenseController>();
    return Obx(() {
      final month = ec.selectedMonth.value;
      final list = sc.employees.toList();
      final active = list.where((e) => e.isActive).toList();
      final due = active
          .where((e) => sc.salaryFor(e.id, month) == null)
          .fold<double>(0, (s, e) => s + e.monthlySalary);
      final paid = sc.payments
          .where((p) => p.isSalary && p.month == monthKey(month))
          .fold<double>(0, (s, p) => s + p.amount);
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
          child: Row(children: [
            _stat('Staff', '${active.length}', AppColors.primary),
            const SizedBox(width: 10),
            _stat('Salary paid · ${monthLabel(month)}', _rs(paid),
                AppColors.green),
            const SizedBox(width: 10),
            _stat('Salary still to pay', _rs(due), AppColors.orange),
            const Spacer(),
            _Btn('Add employee', Icons.person_add_alt_1_rounded,
                AppColors.primary, () => Get.dialog(const _EmployeeDialog())),
          ]),
        ),
        Expanded(
          child: list.isEmpty
              ? Center(
                  child: Text(
                      'No employees yet.\nTap "Add employee" to add your salesmen and helpers.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: C.textSub, fontSize: 13)))
              : ListView(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                  children: [for (final e in list) _EmployeeCard(emp: e)]),
        ),
      ]);
    });
  }

  Widget _stat(String l, String v, Color c) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
            color: C.card,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: C.cardBorder)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l, style: TextStyle(color: C.textSub, fontSize: 10.5)),
          const SizedBox(height: 2),
          Text(v,
              style: TextStyle(
                  color: c, fontSize: 15, fontWeight: FontWeight.w800)),
        ]),
      );
}

class _EmployeeCard extends StatelessWidget {
  final Employee emp;
  const _EmployeeCard({required this.emp});

  @override
  Widget build(BuildContext context) => Obx(() => _content(context));

  Widget _content(BuildContext context) {
    final sc = StaffController.ensure();
    final ec = Get.find<ExpenseController>();
    final month = ec.selectedMonth.value;
    final paid = sc.salaryFor(emp.id, month);
    final adv = sc.advanceOutstanding(emp.id);
    return Opacity(
      opacity: emp.isActive ? 1 : 0.55,
      child: _card(Row(children: [
        CircleAvatar(
          radius: 20,
          backgroundColor: AppColors.primary.withOpacity(0.15),
          child: Text(
              emp.name.isEmpty ? '?' : emp.name.characters.first.toUpperCase(),
              style: const TextStyle(
                  color: AppColors.primary, fontWeight: FontWeight.w800)),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 3,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(
                child: Text(emp.name,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: C.text,
                        fontSize: 14,
                        fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: 8),
              _pill(emp.role, AppColors.purple),
              if (!emp.isActive) ...[
                const SizedBox(width: 6),
                _pill('Left', AppColors.red),
              ],
            ]),
            const SizedBox(height: 4),
            Text(
                '${emp.phone.isEmpty ? 'No phone' : emp.phone} · joined ${_date(emp.joinedDate)}'
                '${emp.commissionPct > 0 ? ' · commission ${emp.commissionPct.toStringAsFixed(emp.commissionPct % 1 == 0 ? 0 : 1)}%' : ''}',
                style: TextStyle(color: C.textSub, fontSize: 11.5)),
          ]),
        ),
        Expanded(
          flex: 2,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_rs(emp.monthlySalary),
                style: TextStyle(
                    color: C.text, fontSize: 14, fontWeight: FontWeight.w800)),
            Text('per month',
                style: TextStyle(color: C.textMuted, fontSize: 10.5)),
          ]),
        ),
        Expanded(
          flex: 3,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            paid != null
                ? _pill('✓ ${monthLabel(month)} paid · ${_rs(paid.amount)}',
                    AppColors.green)
                : _pill('${monthLabel(month)} not paid', AppColors.orange),
            if (adv > 0) ...[
              const SizedBox(height: 4),
              Text('Advance to take back: ${_rs(adv)}',
                  style: const TextStyle(
                      color: AppColors.red,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600)),
            ],
          ]),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: Wrap(
              alignment: WrapAlignment.end,
              spacing: 6,
              runSpacing: 6,
              children: [
          if (emp.isActive && paid == null)
            _Btn('Pay salary', Icons.payments_rounded, AppColors.green,
                () => Get.dialog(_PaySalaryDialog(emp: emp, month: month)),
                small: true),
          if (emp.isActive)
            _Btn('Advance', Icons.add_card_rounded, AppColors.orange,
                () => Get.dialog(_AdvanceDialog(emp: emp)),
                small: true, filled: false),
          _Btn('History', Icons.history_rounded, AppColors.primary,
              () => Get.dialog(_HistoryDialog(emp: emp)),
              small: true, filled: false),
          _Btn('Edit', Icons.edit_rounded, C.textSub,
              () => Get.dialog(_EmployeeDialog(emp: emp)),
              small: true, filled: false),
        ])),
      ])),
    );
  }
}

// ─── Add / edit employee ─────────────────────────────────────────────────────

class _EmployeeDialog extends StatefulWidget {
  final Employee? emp;
  const _EmployeeDialog({this.emp});
  @override
  State<_EmployeeDialog> createState() => _EmployeeDialogState();
}

class _EmployeeDialogState extends State<_EmployeeDialog> {
  late final _name = TextEditingController(text: widget.emp?.name ?? '');
  late final _phone = TextEditingController(text: widget.emp?.phone ?? '');
  late final _salary = TextEditingController(
      text: (widget.emp?.monthlySalary ?? 0) > 0
          ? widget.emp!.monthlySalary.toStringAsFixed(0)
          : '');
  late final _comm = TextEditingController(
      text: (widget.emp?.commissionPct ?? 0) > 0
          ? widget.emp!.commissionPct.toString()
          : '');
  late final _notes = TextEditingController(text: widget.emp?.notes ?? '');
  late String _role = widget.emp?.role ?? 'Salesman';
  late DateTime _joined = widget.emp?.joinedDate ?? DateTime.now();
  late bool _active = widget.emp?.isActive ?? true;
  late String _userId = widget.emp?.userId ?? '';

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _salary.dispose();
    _comm.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) return _err('Enter the name');
    final comm = _num(_comm);
    if (comm < 0 || comm > 100) return _err('Commission must be 0 to 100 %');
    final now = DateTime.now();
    final e = Employee(
      id: widget.emp?.id ?? newId(),
      name: _name.text.trim(),
      phone: _phone.text.trim(),
      role: _role,
      monthlySalary: _num(_salary),
      joinedDate: _joined,
      isActive: _active,
      commissionPct: comm,
      userId: _userId,
      notes: _notes.text.trim(),
      createdAt: widget.emp?.createdAt ?? now,
      updatedAt: now,
    );
    Get.back();
    await StaffController.ensure().saveEmployee(e);
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
        context: context,
        initialDate: _joined,
        firstDate: DateTime(2010),
        lastDate: DateTime(2100));
    if (d != null) setState(() => _joined = d);
  }

  @override
  Widget build(BuildContext context) {
    final sc = StaffController.ensure();
    final ids = ['', ...sc.users.map((u) => u.id)];
    final labels = {
      '': 'No login (just salary)',
      for (final u in sc.users) u.id: '${u.name} (${u.username})',
    };
    return _Dlg(
      title: widget.emp == null ? 'Add employee' : 'Edit employee',
      emoji: '👤',
      okLabel: 'Save',
      onOk: _save,
      body: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _lbl('Name'),
        _tf(_name, 'Full name', autofocus: true),
        _lbl('Phone'),
        _tf(_phone, '03xx xxxxxxx'),
        _lbl('Job'),
        _drop(_role, Employee.roles, (v) => setState(() => _role = v!)),
        _lbl('Monthly salary (Rs)'),
        _tf(_salary, 'e.g. 25000', number: true),
        _lbl('Joining date'),
        GestureDetector(
          onTap: _pickDate,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            decoration: BoxDecoration(
                color: C.bg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: C.cardBorder)),
            child: Text(_date(_joined),
                style: TextStyle(color: C.text, fontSize: 13)),
          ),
        ),
        _lbl('His Posora login (only needed for commission)'),
        _drop(_userId, ids, (v) => setState(() => _userId = v ?? ''),
            labels: labels),
        _lbl('Commission on his sales (%) — leave empty for none'),
        _tf(_comm, 'e.g. 2', number: true),
        Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
                'Commission is added when you pay his salary, from what he sold under his login that month. Leave it empty if you do not pay commission.',
                style: TextStyle(color: C.textMuted, fontSize: 11)),
          ),
        _lbl('Notes'),
        _tf(_notes, 'optional', done: _save),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          activeColor: AppColors.primary,
          title: Text('Currently working here',
              style: TextStyle(color: C.text, fontSize: 13)),
          value: _active,
          onChanged: (v) => setState(() => _active = v),
        ),
        if (widget.emp != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _Btn('Delete employee', Icons.delete_outline_rounded,
                AppColors.red, () async {
              if (await _confirm('Delete employee',
                  'Delete ${widget.emp!.name} and his salary history? Past expenses stay in the Expenses list.')) {
                Get.back();
                await StaffController.ensure().deleteEmployee(widget.emp!);
              }
            }, filled: false, small: true),
          ),
      ]),
    );
  }
}

// ─── Pay salary ──────────────────────────────────────────────────────────────

class _PaySalaryDialog extends StatefulWidget {
  final Employee emp;
  final DateTime month;
  const _PaySalaryDialog({required this.emp, required this.month});
  @override
  State<_PaySalaryDialog> createState() => _PaySalaryDialogState();
}

class _PaySalaryDialogState extends State<_PaySalaryDialog> {
  late final _base =
      TextEditingController(text: widget.emp.monthlySalary.toStringAsFixed(0));
  final _bonus = TextEditingController();
  final _comm = TextEditingController();
  final _adv = TextEditingController();
  final _note = TextEditingController();
  String _method = 'Cash';
  double _sales = 0;
  bool _saving = false;
  late final double _outstanding =
      StaffController.ensure().advanceOutstanding(widget.emp.id);

  @override
  void initState() {
    super.initState();
    _adv.text = _outstanding > 0 ? _suggestAdvance().toStringAsFixed(0) : '';
    _loadCommission();
  }

  double _suggestAdvance() {
    final gross = _num(_base) + _num(_bonus) + _num(_comm);
    return _outstanding < gross ? _outstanding : gross;
  }

  Future<void> _loadCommission() async {
    if (widget.emp.commissionPct <= 0) return;
    final r = await StaffController.ensure()
        .commissionFor(widget.emp, widget.month);
    if (!mounted) return;
    setState(() {
      _sales = r.sales;
      _comm.text = r.commission > 0 ? r.commission.toStringAsFixed(0) : '';
    });
  }

  @override
  void dispose() {
    _base.dispose();
    _bonus.dispose();
    _comm.dispose();
    _adv.dispose();
    _note.dispose();
    super.dispose();
  }

  double get _net =>
      _num(_base) + _num(_bonus) + _num(_comm) - _num(_adv);

  Future<void> _pay() async {
    if (_saving) return;
    if (_num(_base) <= 0 && _num(_bonus) <= 0 && _num(_comm) <= 0) {
      return _err('Enter the salary');
    }
    if (_net < 0) return _err('Advance taken off is more than the salary');
    _saving = true;
    final ok = await StaffController.ensure().paySalary(
      emp: widget.emp,
      month: widget.month,
      base: _num(_base),
      bonus: _num(_bonus),
      commission: _num(_comm),
      advanceRepaid: _num(_adv),
      note: _note.text.trim(),
      method: _method,
    );
    _saving = false;
    if (ok) Get.back();
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.emp;
    return _Dlg(
      title: 'Pay salary · ${e.name}',
      emoji: '💵',
      okLabel: 'Pay ${_rs(_net < 0 ? 0 : _net)}',
      onOk: _pay,
      body: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text('For ${monthLabel(widget.month)}',
              style: TextStyle(color: C.textSub, fontSize: 12)),
        ),
        _lbl('Salary (Rs)'),
        _tf(_base, '', number: true, autofocus: true,
            onChanged: (_) => setState(() {})),
        if (e.commissionPct > 0) ...[
          _lbl(
              'Commission (Rs) — ${e.commissionPct}% of his sales ${_rs(_sales)}'),
          _tf(_comm, '0', number: true, onChanged: (_) => setState(() {})),
        ],
        _lbl('Bonus (Rs) — optional'),
        _tf(_bonus, '0', number: true, onChanged: (_) => setState(() {})),
        if (_outstanding > 0) ...[
          _lbl('Take off advance (Rs) — he owes ${_rs(_outstanding)}'),
          _tf(_adv, '0', number: true, onChanged: (_) => setState(() {})),
        ],
        _lbl('Note'),
        _tf(_note, 'optional', done: _pay),
        _lbl('Paid by'),
        _drop(_method, _methods, (v) => setState(() => _method = v!)),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
              color: AppColors.green.withOpacity(0.10),
              borderRadius: BorderRadius.circular(10)),
          child: Row(children: [
            Text('He receives',
                style: TextStyle(color: C.textSub, fontSize: 12.5)),
            const Spacer(),
            Text(_rs(_net < 0 ? 0 : _net),
                style: const TextStyle(
                    color: AppColors.green,
                    fontSize: 17,
                    fontWeight: FontWeight.w800)),
          ]),
        ),
        const SizedBox(height: 8),
      ]),
    );
  }
}

// ─── Advance ─────────────────────────────────────────────────────────────────

class _AdvanceDialog extends StatefulWidget {
  final Employee emp;
  const _AdvanceDialog({required this.emp});
  @override
  State<_AdvanceDialog> createState() => _AdvanceDialogState();
}

class _AdvanceDialogState extends State<_AdvanceDialog> {
  final _amount = TextEditingController();
  final _note = TextEditingController();
  String _method = 'Cash';
  bool _saving = false;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final a = _num(_amount);
    if (a <= 0) return _err('Enter the amount');
    _saving = true;
    final ok = await StaffController.ensure().giveAdvance(
        emp: widget.emp, amount: a, note: _note.text.trim(), method: _method);
    _saving = false;
    if (ok) Get.back();
  }

  @override
  Widget build(BuildContext context) {
    final owes = StaffController.ensure().advanceOutstanding(widget.emp.id);
    return _Dlg(
      title: 'Advance · ${widget.emp.name}',
      emoji: '🤝',
      width: 400,
      okLabel: 'Give advance',
      onOk: _save,
      body: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (owes > 0)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text('He already owes ${_rs(owes)} from earlier advances.',
                style: const TextStyle(color: AppColors.orange, fontSize: 12)),
          ),
        _lbl('Amount (Rs)'),
        _tf(_amount, 'e.g. 5000', number: true, autofocus: true),
        _lbl('Note'),
        _tf(_note, 'optional', done: _save),
        _lbl('Paid by'),
        _drop(_method, _methods, (v) => setState(() => _method = v!)),
        Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 8),
          child: Text(
              'It is saved as an expense today and is taken off his next salary when you pay it.',
              style: TextStyle(color: C.textMuted, fontSize: 11)),
        ),
      ]),
    );
  }
}

// ─── History ─────────────────────────────────────────────────────────────────

class _HistoryDialog extends StatelessWidget {
  final Employee emp;
  const _HistoryDialog({required this.emp});

  @override
  Widget build(BuildContext context) {
    final sc = StaffController.ensure();
    return Obx(() {
      final list = sc.paymentsOf(emp.id);
      final owes = sc.advanceOutstanding(emp.id);
      return _Dlg(
        title: '${emp.name} · payments',
        emoji: '🧾',
        width: 520,
        okLabel: 'Close',
        onOk: () => Get.back(),
        body: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (owes > 0)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text('Advance still to take back: ${_rs(owes)}',
                  style: const TextStyle(
                      color: AppColors.red,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700)),
            ),
          const SizedBox(height: 10),
          if (list.isEmpty)
            Padding(
              padding: const EdgeInsets.all(20),
              child: Center(
                  child: Text('Nothing paid yet',
                      style: TextStyle(color: C.textSub, fontSize: 13))),
            ),
          for (final p in list)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                  color: C.bg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: C.cardBorder)),
              child: Row(children: [
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                            p.isSalary
                                ? 'Salary · ${p.month}'
                                : 'Advance',
                            style: TextStyle(
                                color: C.text,
                                fontSize: 13,
                                fontWeight: FontWeight.w600)),
                        Text(
                            [
                              _date(p.createdAt),
                              if (p.bonus > 0) 'bonus ${_rs(p.bonus)}',
                              if (p.commission > 0)
                                'commission ${_rs(p.commission)}',
                              if (p.advanceRepaid > 0)
                                'advance off ${_rs(p.advanceRepaid)}',
                              if (p.note.isNotEmpty) p.note,
                            ].join(' · '),
                            style: TextStyle(
                                color: C.textSub, fontSize: 11)),
                      ]),
                ),
                Text(_rs(p.amount),
                    style: TextStyle(
                        color: p.isAdvance ? AppColors.orange : AppColors.green,
                        fontWeight: FontWeight.w800,
                        fontSize: 13)),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () async {
                    if (await _confirm('Delete payment',
                        'Delete this payment AND its expense? Use this only if it was entered by mistake.')) {
                      await sc.deletePayment(p);
                    }
                  },
                  child: const Icon(Icons.delete_outline_rounded,
                      color: AppColors.red, size: 18),
                ),
              ]),
            ),
        ]),
      );
    });
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  Bills tab
// ═══════════════════════════════════════════════════════════════════════════════

class BillsTab extends StatelessWidget {
  const BillsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final sc = StaffController.ensure();
    final ec = Get.find<ExpenseController>();
    return Obx(() {
      final month = ec.selectedMonth.value;
      final list = sc.bills.toList();
      final active = list.where((b) => b.isActive).toList();
      double paid = 0, left = 0;
      for (final b in active) {
        final p = sc.paidFor(b.id, month);
        if (p != null) {
          paid += p.amount;
        } else {
          left += b.usualAmount;
        }
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
          child: Row(children: [
            _stat('Paid · ${monthLabel(month)}', _rs(paid), AppColors.green),
            const SizedBox(width: 10),
            _stat('Still to pay (usual)', _rs(left), AppColors.orange),
            const Spacer(),
            _Btn('Add bill', Icons.add_rounded, AppColors.primary,
                () => Get.dialog(const _BillDialog())),
          ]),
        ),
        Expanded(
          child: list.isEmpty
              ? Center(
                  child: Text(
                      'No bills yet.\nAdd your electricity (PESCO) meters, gas, internet and rent.\nA shop can have more than one electricity bill.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: C.textSub, fontSize: 13)))
              : ListView(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                  children: [for (final b in list) _BillCard(bill: b)]),
        ),
      ]);
    });
  }

  Widget _stat(String l, String v, Color c) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
            color: C.card,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: C.cardBorder)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l, style: TextStyle(color: C.textSub, fontSize: 10.5)),
          const SizedBox(height: 2),
          Text(v,
              style: TextStyle(
                  color: c, fontSize: 15, fontWeight: FontWeight.w800)),
        ]),
      );
}

class _BillCard extends StatelessWidget {
  final BillAccount bill;
  const _BillCard({required this.bill});

  @override
  Widget build(BuildContext context) => Obx(() => _content(context));

  Widget _content(BuildContext context) {
    final sc = StaffController.ensure();
    final ec = Get.find<ExpenseController>();
    final month = ec.selectedMonth.value;
    final st = sc.statusOf(bill, month);
    final paid = sc.paidFor(bill.id, month);

    Widget status;
    switch (st.state) {
      case BillState.paid:
        status = _pill('✓ Paid ${_rs(paid?.amount ?? 0)}', AppColors.green);
        break;
      case BillState.overdue:
        status = _pill('Overdue ${-st.days} day${st.days == -1 ? '' : 's'}',
            AppColors.red);
        break;
      case BillState.dueSoon:
        status = _pill(
            st.days == 0 ? 'Due TODAY' : 'Due in ${st.days} day${st.days == 1 ? '' : 's'}',
            AppColors.orange);
        break;
      case BillState.upcoming:
        status = _pill('Due in ${st.days} days', AppColors.primary);
        break;
    }

    return Opacity(
      opacity: bill.isActive ? 1 : 0.55,
      child: _card(Row(children: [
        Text(bill.emoji, style: const TextStyle(fontSize: 26)),
        const SizedBox(width: 12),
        Expanded(
          flex: 4,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(bill.name,
                style: TextStyle(
                    color: C.text, fontSize: 14, fontWeight: FontWeight.w700)),
            const SizedBox(height: 3),
            Text(
                '${bill.kind}${bill.provider.isEmpty ? '' : ' · ${bill.provider}'} · due on the ${bill.dueDay}${_ord(bill.dueDay)}',
                style: TextStyle(color: C.textSub, fontSize: 11.5)),
            if (bill.referenceNo.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: SelectableText('Reference no: ${bill.referenceNo}',
                    style: TextStyle(
                        color: C.text,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600)),
              ),
          ]),
        ),
        Expanded(
          flex: 2,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(bill.usualAmount > 0 ? _rs(bill.usualAmount) : '—',
                style: TextStyle(
                    color: C.text, fontSize: 14, fontWeight: FontWeight.w800)),
            Text('usual amount',
                style: TextStyle(color: C.textMuted, fontSize: 10.5)),
          ]),
        ),
        Expanded(flex: 3, child: Align(alignment: Alignment.centerLeft, child: status)),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: Wrap(
              alignment: WrapAlignment.end,
              spacing: 6,
              runSpacing: 6,
              children: [
          if (bill.isPesco && bill.referenceNo.isNotEmpty) ...[
            _Btn('Open PESCO bill', Icons.open_in_new_rounded,
                AppColors.primary, () => sc.openPescoBill(bill),
                small: true, filled: false),
            _Btn('checkbills.pk', Icons.open_in_new_rounded, C.textSub,
                () => sc.openPescoBill(bill, fallback: true),
                small: true, filled: false),
          ],
          if (bill.isActive && paid == null)
            _Btn('Mark paid', Icons.check_circle_rounded, AppColors.green,
                () => Get.dialog(_PayBillDialog(bill: bill, month: month)),
                small: true),
          if (paid != null)
            _Btn('Undo paid', Icons.undo_rounded, AppColors.red, () async {
              if (await _confirm('Undo payment',
                  'Delete this payment AND its expense? Use this only if it was marked paid by mistake.')) {
                await sc.deleteBillPayment(paid);
              }
            }, small: true, filled: false),
          _Btn('Edit', Icons.edit_rounded, C.textSub,
              () => Get.dialog(_BillDialog(bill: bill)),
              small: true, filled: false),
        ])),
      ])),
    );
  }

  String _ord(int d) {
    if (d >= 11 && d <= 13) return 'th';
    switch (d % 10) {
      case 1:
        return 'st';
      case 2:
        return 'nd';
      case 3:
        return 'rd';
      default:
        return 'th';
    }
  }
}

// ─── Add / edit bill ─────────────────────────────────────────────────────────

class _BillDialog extends StatefulWidget {
  final BillAccount? bill;
  const _BillDialog({this.bill});
  @override
  State<_BillDialog> createState() => _BillDialogState();
}

class _BillDialogState extends State<_BillDialog> {
  late String _kind = widget.bill?.kind ?? 'Electricity';
  late final _name = TextEditingController(text: widget.bill?.name ?? '');
  late final _provider = TextEditingController(
      text: widget.bill?.provider ?? 'PESCO');
  late final _ref = TextEditingController(text: widget.bill?.referenceNo ?? '');
  late final _due =
      TextEditingController(text: '${widget.bill?.dueDay ?? 15}');
  late final _usual = TextEditingController(
      text: (widget.bill?.usualAmount ?? 0) > 0
          ? widget.bill!.usualAmount.toStringAsFixed(0)
          : '');
  late bool _active = widget.bill?.isActive ?? true;

  @override
  void dispose() {
    _name.dispose();
    _provider.dispose();
    _ref.dispose();
    _due.dispose();
    _usual.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim().isEmpty ? _kind : _name.text.trim();
    final due = int.tryParse(_due.text.trim()) ?? 0;
    if (due < 1 || due > 31) return _err('Due day must be 1 to 31');
    final b = BillAccount(
      id: widget.bill?.id ?? newId(),
      kind: _kind,
      name: name,
      provider: _provider.text.trim(),
      referenceNo: _ref.text.trim(),
      dueDay: due,
      usualAmount: _num(_usual),
      isActive: _active,
      createdAt: widget.bill?.createdAt ?? DateTime.now(),
    );
    Get.back();
    await StaffController.ensure().saveBill(b);
  }

  @override
  Widget build(BuildContext context) {
    return _Dlg(
      title: widget.bill == null ? 'Add bill' : 'Edit bill',
      emoji: '🧾',
      okLabel: 'Save',
      onOk: _save,
      body: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _lbl('Type'),
        _drop(_kind, BillAccount.kinds, (v) {
          setState(() {
            _kind = v!;
            if (_kind == 'Electricity' && _provider.text.trim().isEmpty) {
              _provider.text = 'PESCO';
            }
          });
        }),
        _lbl('Name'),
        _tf(_name, 'e.g. Shop meter 1', autofocus: true),
        _lbl('Company'),
        _tf(_provider, 'e.g. PESCO, SNGPL, PTCL'),
        _lbl(_kind == 'Electricity'
            ? 'PESCO reference number (14 digits from your bill)'
            : 'Reference / account number'),
        _tf(_ref, '', digitsOnly: _kind == 'Electricity', maxLen: 20),
        _lbl('Due on day of the month'),
        _tf(_due, '1 – 31', digitsOnly: true, maxLen: 2),
        _lbl('Usual amount (Rs) — optional'),
        _tf(_usual, 'e.g. 18000', number: true, done: _save),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          activeColor: AppColors.primary,
          title: Text('Still using this bill',
              style: TextStyle(color: C.text, fontSize: 13)),
          value: _active,
          onChanged: (v) => setState(() => _active = v),
        ),
        if (widget.bill != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _Btn('Delete bill', Icons.delete_outline_rounded,
                AppColors.red, () async {
              if (await _confirm('Delete bill',
                  'Delete ${widget.bill!.name} and its payment list? Past expenses stay in the Expenses list.')) {
                Get.back();
                await StaffController.ensure().deleteBill(widget.bill!);
              }
            }, filled: false, small: true),
          ),
      ]),
    );
  }
}

// ─── Mark a bill paid ────────────────────────────────────────────────────────

class _PayBillDialog extends StatefulWidget {
  final BillAccount bill;
  final DateTime month;
  const _PayBillDialog({required this.bill, required this.month});
  @override
  State<_PayBillDialog> createState() => _PayBillDialogState();
}

class _PayBillDialogState extends State<_PayBillDialog> {
  late final _amount = TextEditingController(
      text: widget.bill.usualAmount > 0
          ? widget.bill.usualAmount.toStringAsFixed(0)
          : '');
  String _method = 'Cash';
  bool _saving = false;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final a = _num(_amount);
    if (a <= 0) return _err('Enter the bill amount');
    _saving = true;
    final ok = await StaffController.ensure()
        .payBill(bill: widget.bill, month: widget.month, amount: a, method: _method);
    _saving = false;
    if (ok) Get.back();
  }

  @override
  Widget build(BuildContext context) => _Dlg(
        title: '${widget.bill.name} · ${monthLabel(widget.month)}',
        emoji: widget.bill.emoji,
        width: 400,
        okLabel: 'Mark paid',
        onOk: _save,
        body: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _lbl('Amount you paid (Rs)'),
          _tf(_amount, 'Amount on the bill', number: true, autofocus: true,
              done: _save),
          _lbl('Paid by'),
          _drop(_method, _methods, (v) => setState(() => _method = v!)),
          Padding(
            padding: const EdgeInsets.only(top: 10, bottom: 8),
            child: Text('It is saved as a "Bill" expense for this month.',
                style: TextStyle(color: C.textMuted, fontSize: 11)),
          ),
        ]),
      );
}
