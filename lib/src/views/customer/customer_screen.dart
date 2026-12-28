import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:posora/src/controllers/customer_controller.dart';
import 'package:posora/src/theme/ai_app_theme.dart';

class CustomersScreen extends StatelessWidget {
  CustomersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<CustomerController>();

    return Container(
      color: C.bg,
      child: Column(
        children: [
          _Toolbar(),
          _SummaryBar(),
          Divider(color: C.cardBorder, height: 1),
          _TableHeader(),
          Divider(color: C.cardBorder, height: 1),
          Expanded(
            child: Obx(() {
              final list = ctrl.filteredCustomers;
              if (list.isEmpty) {
                return Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const Text('👥', style: TextStyle(fontSize: 48)),
                    const SizedBox(height: 12),
                    Text('No customers found',
                        style: TextStyle(
                            color: C.text,
                            fontSize: 15,
                            fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    Text('Add your first customer with the button above',
                        style: TextStyle(color: C.textSub, fontSize: 12)),
                  ]),
                );
              }
              return ListView.separated(
                itemCount: list.length,
                separatorBuilder: (_, __) =>
                    Divider(color: C.cardBorder, height: 1),
                itemBuilder: (_, i) => _CustomerRow(customer: list[i]),
              );
            }),
          ),
        ],
      ),
    );
  }
}

// ─── Toolbar ──────────────────────────────────────────────────────────────────

class _Toolbar extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<CustomerController>();
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 12),
      child: Row(children: [
        SizedBox(
          width: 240,
          child: TextField(
            controller: ctrl.searchController,
            onChanged: (v) => ctrl.searchQuery.value = v,
            style: TextStyle(color: C.text, fontSize: 13),
            decoration: InputDecoration(
              hintText: 'Search name or phone...',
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
                          Icon(Icons.close_rounded, color: C.textSub, size: 15))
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
        const SizedBox(width: 10),
        Obx(() => Row(children: [
              _filterChip(ctrl, 'All'),
              const SizedBox(width: 6),
              _filterChip(ctrl, 'Kata Due'),
              const SizedBox(width: 6),
              _filterChip(ctrl, 'Clear'),
            ])),
        const SizedBox(width: 10),
        Obx(() => Container(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                  color: C.card,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: C.cardBorder)),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: ctrl.sortBy.value,
                  dropdownColor: C.card,
                  style: TextStyle(color: C.textSub, fontSize: 12),
                  items: ['Name', 'Balance', 'Visits', 'Recent']
                      .map((s) => DropdownMenuItem(
                          value: s,
                          child: Text('Sort: $s',
                              style:
                                  TextStyle(color: C.textSub, fontSize: 12))))
                      .toList(),
                  onChanged: (v) => ctrl.sortBy.value = v!,
                ),
              ),
            )),
        const Spacer(),
        GestureDetector(
          onTap: () => _showCustomerDialog(context),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(8)),
            child: const Row(children: [
              Icon(Icons.person_add_rounded, color: Colors.white, size: 15),
              SizedBox(width: 7),
              Text('Add Customer',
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

  Widget _filterChip(CustomerController ctrl, String label) {
    final isActive = ctrl.filterStatus.value == label;
    return GestureDetector(
      onTap: () => ctrl.filterStatus.value = label,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: isActive ? AppColors.primary.withOpacity(0.15) : C.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color: isActive ? AppColors.primary : C.cardBorder,
              width: isActive ? 1.5 : 1),
        ),
        child: Text(label,
            style: TextStyle(
                color: isActive ? AppColors.primary : C.textSub,
                fontSize: 12,
                fontWeight: isActive ? FontWeight.w600 : FontWeight.w400)),
      ),
    );
  }
}

// ─── Summary bar ──────────────────────────────────────────────────────────────

class _SummaryBar extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<CustomerController>();
    return Obx(() => Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 10),
          child: Row(children: [
            _chip('${ctrl.customers.length} Total', AppColors.primary),
            const SizedBox(width: 8),
            if (ctrl.kataCount > 0) ...[
              _chip('${ctrl.kataCount} Kata Due', AppColors.orange),
              const SizedBox(width: 8),
              _chip('Rs ${_fmt(ctrl.totalKata)} Outstanding', AppColors.red),
            ],
          ]),
        ));
  }

  Widget _chip(String label, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: color.withOpacity(0.3))),
        child: Text(label,
            style: TextStyle(
                color: color, fontSize: 11, fontWeight: FontWeight.w600)),
      );
}

// ─── Table header ─────────────────────────────────────────────────────────────

class _TableHeader extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
      color: C.card.withOpacity(0.5),
      child: Row(children: [
        const SizedBox(width: 42),
        _h('Customer', flex: 3),
        _h('Phone', flex: 2),
        _h('Address', flex: 3),
        _h('Kata (Rs)', flex: 2),
        _h('Limit', flex: 2),
        _h('Visits', flex: 1),
        _h('Last Visit', flex: 2),
        _h('Status', flex: 2),
        const SizedBox(width: 96),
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

// ─── Customer row ─────────────────────────────────────────────────────────────

class _CustomerRow extends StatefulWidget {
  final Customer customer;
  const _CustomerRow({required this.customer});
  @override
  State<_CustomerRow> createState() => _CustomerRowState();
}

class _CustomerRowState extends State<_CustomerRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<CustomerController>();
    final c = widget.customer;
    final hasKata = c.kataBalance > 0;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        color:
            _hovered ? AppColors.primary.withOpacity(0.04) : Colors.transparent,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 13),
        child: Row(children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.15),
                shape: BoxShape.circle),
            child: Center(
                child: Text(c.initials,
                    style: const TextStyle(
                        color: AppColors.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700))),
          ),
          const SizedBox(width: 8),
          Expanded(
              flex: 3,
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(c.name,
                        style: TextStyle(
                            color: c.isActive ? C.text : C.textMuted,
                            fontSize: 13,
                            fontWeight: FontWeight.w600),
                        overflow: TextOverflow.ellipsis),
                    if (c.notes.isNotEmpty)
                      Text(c.notes,
                          style: TextStyle(color: C.textMuted, fontSize: 10),
                          overflow: TextOverflow.ellipsis),
                  ])),
          Expanded(
              flex: 2,
              child: Text(c.phone,
                  style: TextStyle(color: C.textSub, fontSize: 13))),
          Expanded(
              flex: 3,
              child: Text(c.address.isNotEmpty ? c.address : '—',
                  style: TextStyle(color: C.textSub, fontSize: 12),
                  overflow: TextOverflow.ellipsis)),
          // Kata balance
          Expanded(
              flex: 2,
              child: hasKata
                  ? Text('Rs ${_fmt(c.kataBalance)}',
                      style: const TextStyle(
                          color: AppColors.red,
                          fontSize: 13,
                          fontWeight: FontWeight.w700))
                  : Text('—',
                      style: TextStyle(color: C.textMuted, fontSize: 13))),
          // Kata limit ← NEW column
          Expanded(
              flex: 2,
              child: c.kataLimit > 0
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                          Text('Rs ${_fmt(c.kataLimit)}',
                              style: const TextStyle(
                                  color: AppColors.orange,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600)),
                          if (hasKata)
                            Text(
                                '${((c.debtAmount / c.kataLimit) * 100).clamp(0, 100).toStringAsFixed(0)}% used',
                                style: TextStyle(
                                    color: c.debtAmount >= c.kataLimit
                                        ? AppColors.red
                                        : C.textMuted,
                                    fontSize: 10)),
                        ])
                  : Text('No limit',
                      style: TextStyle(color: C.textMuted, fontSize: 11))),
          Expanded(
              flex: 1,
              child: Text('${c.totalVisits}',
                  style: TextStyle(color: C.textSub, fontSize: 13))),
          Expanded(
              flex: 2,
              child: Text(c.lastVisit != null ? _dateStr(c.lastVisit!) : '—',
                  style: TextStyle(color: C.textSub, fontSize: 12))),
          Expanded(
              flex: 2,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: hasKata
                      ? AppColors.orange.withOpacity(0.12)
                      : AppColors.green.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                          color: hasKata ? AppColors.orange : AppColors.green,
                          shape: BoxShape.circle)),
                  const SizedBox(width: 5),
                  Text(hasKata ? 'Kata Due' : 'Clear',
                      style: TextStyle(
                          color: hasKata ? AppColors.orange : AppColors.green,
                          fontSize: 11,
                          fontWeight: FontWeight.w600)),
                ]),
              )),
          SizedBox(
            width: 96,
            child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              _iconBtn(Icons.history_rounded, AppColors.primary,
                  () => _showHistoryDialog(context, c),
                  tooltip: 'History'),
              const SizedBox(width: 5),
              _iconBtn(Icons.edit_rounded, AppColors.green,
                  () => _showCustomerDialog(context, customer: c),
                  tooltip: 'Edit'),
              const SizedBox(width: 5),
              _iconBtn(Icons.delete_outline_rounded, AppColors.red,
                  () => _confirmDelete(context, ctrl, c),
                  tooltip: 'Delete'),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _iconBtn(IconData icon, Color color, VoidCallback onTap,
          {String tooltip = ''}) =>
      Tooltip(
          message: tooltip,
          child: GestureDetector(
              onTap: onTap,
              child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                      color: color.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(7)),
                  child: Icon(icon, size: 15, color: color))));

  String _dateStr(DateTime d) => '${d.day}/${d.month}/${d.year}';

  void _confirmDelete(
      BuildContext context, CustomerController ctrl, Customer c) {
    showDialog(
        context: context,
        builder: (_) => AlertDialog(
              backgroundColor: C.card,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
              title: Text('Delete Customer?',
                  style: TextStyle(color: C.text, fontWeight: FontWeight.w700)),
              content: Text(
                  'This will permanently remove "${c.name}" and all their history.',
                  style: TextStyle(color: C.textSub, fontSize: 13)),
              actions: [
                TextButton(
                    onPressed: () => Get.back(),
                    child: Text('Cancel', style: TextStyle(color: C.textSub))),
                GestureDetector(
                  onTap: () {
                    ctrl.deleteCustomer(c.id);
                    Get.back();
                  },
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                        color: AppColors.red.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(8),
                        border:
                            Border.all(color: AppColors.red.withOpacity(0.4))),
                    child: const Text('Delete',
                        style: TextStyle(
                            color: AppColors.red, fontWeight: FontWeight.w600)),
                  ),
                ),
              ],
            ));
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  Add / Edit Customer Dialog
// ═══════════════════════════════════════════════════════════════════════════════

void _showCustomerDialog(BuildContext context, {Customer? customer}) {
  showDialog(
      context: context, builder: (_) => _CustomerDialog(customer: customer));
}

class _CustomerDialog extends StatefulWidget {
  final Customer? customer;
  const _CustomerDialog({this.customer});
  @override
  State<_CustomerDialog> createState() => _CustomerDialogState();
}

class _CustomerDialogState extends State<_CustomerDialog> {
  final ctrl = Get.find<CustomerController>();

  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _notesCtrl;
  late final TextEditingController _kataCtrl;
  late final TextEditingController _kataLimitCtrl; // ← NEW
  bool _isActive = true;

  // Enter moves to the next box; Enter in the last one saves.
  final _nameF = FocusNode();
  final _phoneF = FocusNode();
  final _addrF = FocusNode();
  final _kataF = FocusNode();
  final _notesF = FocusNode();
  final _limitF = FocusNode();

  bool get _isEditing => widget.customer != null;

  @override
  void initState() {
    super.initState();
    final c = widget.customer;
    _nameCtrl = TextEditingController(text: c?.name ?? '');
    _phoneCtrl = TextEditingController(text: c?.phone ?? '');
    _addressCtrl = TextEditingController(text: c?.address ?? '');
    _notesCtrl = TextEditingController(text: c?.notes ?? '');
    _kataCtrl = TextEditingController(
        text: c != null && c.kataBalance > 0
            ? c.kataBalance.toStringAsFixed(0)
            : '');
    // ← NEW: pre-fill kata limit if set
    _kataLimitCtrl = TextEditingController(
        text:
            c != null && c.kataLimit > 0 ? c.kataLimit.toStringAsFixed(0) : '');
    _isActive = c?.isActive ?? true;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _notesCtrl.dispose();
    _kataCtrl.dispose();
    _kataLimitCtrl.dispose(); // ← NEW
    for (final f in [_nameF, _phoneF, _addrF, _kataF, _notesF, _limitF]) {
      f.dispose();
    }
    super.dispose();
  }

  void _save() {
    if (_nameCtrl.text.trim().isEmpty) {
      _nameF.requestFocus();
      Get.snackbar('Required', 'Name cannot be empty',
          backgroundColor: C.card, colorText: AppColors.red);
      return;
    }
    if (_phoneCtrl.text.trim().isEmpty) {
      _phoneF.requestFocus();
      Get.snackbar('Required', 'Phone cannot be empty',
          backgroundColor: C.card, colorText: AppColors.red);
      return;
    }

    final updated = Customer(
      id: _isEditing ? widget.customer!.id : ctrl.generateId(),
      name: _nameCtrl.text.trim(),
      phone: _phoneCtrl.text.trim(),
      address: _addressCtrl.text.trim(),
      notes: _notesCtrl.text.trim(),
      kataBalance: double.tryParse(_kataCtrl.text) ?? 0,
      kataLimit: double.tryParse(_kataLimitCtrl.text) ?? 0, // ← NEW
      totalSpent: widget.customer?.totalSpent ?? 0,
      totalVisits: widget.customer?.totalVisits ?? 0,
      joinedDate: widget.customer?.joinedDate ?? DateTime.now(),
      lastVisit: widget.customer?.lastVisit,
      isActive: _isActive,
      createdAt: widget.customer?.createdAt ?? DateTime.now(),
      updatedAt: DateTime.now(),
    );

    _isEditing ? ctrl.updateCustomer(updated) : ctrl.addCustomer(updated);
    Get.back();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        width: 460,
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
                      color: AppColors.primary.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(10)),
                  child: Center(
                      child: Icon(
                          _isEditing
                              ? Icons.edit_rounded
                              : Icons.person_add_rounded,
                          color: AppColors.primary,
                          size: 18))),
              const SizedBox(width: 10),
              Text(_isEditing ? 'Edit Customer' : 'Add New Customer',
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

          // Form
          Padding(
            padding: const EdgeInsets.all(20),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              // Name + Phone
              Row(children: [
                Expanded(
                    child: _field('Full Name *', _nameCtrl,
                        hint: 'e.g. Ali Hassan',
                        focus: _nameF,
                        autofocus: !_isEditing,
                        onNext: _phoneF)),
                const SizedBox(width: 12),
                Expanded(
                    child: _field('Phone *', _phoneCtrl,
                        hint: '03XX-XXXXXXX',
                        focus: _phoneF,
                        onNext: _addrF,
                        keyboardType: TextInputType.phone)),
              ]),
              const SizedBox(height: 14),

              // Address
              _field('Address', _addressCtrl,
                  hint: 'Street, Area, City', focus: _addrF, onNext: _kataF),
              const SizedBox(height: 14),

              // Kata + Notes
              Row(children: [
                Expanded(
                    child: _field(
                  _isEditing ? 'Kata Balance (Rs)' : 'Opening Kata (Rs)',
                  _kataCtrl,
                  hint: '0',
                  focus: _kataF,
                  onNext: _notesF,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[\d.]'))
                  ],
                )),
                const SizedBox(width: 12),
                Expanded(
                    child: _field('Notes', _notesCtrl,
                        hint: 'Internal note...',
                        focus: _notesF,
                        onNext: _limitF)),
              ]),
              const SizedBox(height: 14),

              // ── Kata Limit ── NEW ─────────────────────────────────────
              _field(
                'Kata Limit (Rs)  —  0 = no limit',
                _kataLimitCtrl,
                hint: 'e.g. 20000',
                focus: _limitF,
                onNext: null, // last box: Enter saves
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[\d.]'))
                ],
              ),
              const SizedBox(height: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.orange.withOpacity(0.06),
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(color: AppColors.orange.withOpacity(0.2)),
                ),
                child: Row(children: [
                  Icon(Icons.lock_rounded, color: AppColors.orange, size: 13),
                  SizedBox(width: 7),
                  Expanded(
                      child: Text(
                    'When limit is reached, new kata sales are blocked. Dokandar can update anytime.',
                    style: TextStyle(color: C.textSub, fontSize: 11),
                  )),
                ]),
              ),
              const SizedBox(height: 14),

              // Active toggle
              GestureDetector(
                onTap: () => setState(() => _isActive = !_isActive),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  decoration: BoxDecoration(
                      color: C.bg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: C.cardBorder)),
                  child: Row(children: [
                    Icon(
                        _isActive
                            ? Icons.check_circle_rounded
                            : Icons.cancel_rounded,
                        size: 16,
                        color: _isActive ? AppColors.green : C.textMuted),
                    const SizedBox(width: 10),
                    Text('Active Customer',
                        style: TextStyle(
                            color: C.text,
                            fontSize: 13,
                            fontWeight: FontWeight.w500)),
                    const Spacer(),
                    Switch(
                        value: _isActive,
                        onChanged: (v) => setState(() => _isActive = v),
                        activeColor: AppColors.green,
                        inactiveTrackColor: C.cardBorder),
                  ]),
                ),
              ),
            ]),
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
                    ctrl.deleteCustomer(widget.customer!.id);
                    Get.back();
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    margin: const EdgeInsets.only(right: 10),
                    decoration: BoxDecoration(
                        color: AppColors.red.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(10),
                        border:
                            Border.all(color: AppColors.red.withOpacity(0.3))),
                    child: Row(children: [
                      Icon(Icons.delete_outline_rounded,
                          color: AppColors.red, size: 15),
                      const SizedBox(width: 6),
                      Text('Delete',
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
                        Text(_isEditing ? 'Save Changes' : 'Add Customer',
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 14)),
                      ]),
                ),
              )),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    String hint = '',
    TextInputType keyboardType = TextInputType.text,
    List<TextInputFormatter>? inputFormatters,
    required FocusNode focus,
    FocusNode? onNext, // null = last box, Enter saves
    bool autofocus = false,
  }) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label,
            style: TextStyle(
                color: C.textSub, fontSize: 11, fontWeight: FontWeight.w600)),
        const SizedBox(height: 5),
        Focus(
          canRequestFocus: false,
          skipTraversal: true,
          onKeyEvent: (n, e) {
            if (e is! KeyDownEvent) return KeyEventResult.ignored;
            final k = e.logicalKey;
            if (k == LogicalKeyboardKey.enter ||
                k == LogicalKeyboardKey.numpadEnter) {
              onNext != null ? onNext.requestFocus() : _save();
              return KeyEventResult.handled;
            }
            if (k == LogicalKeyboardKey.escape) {
              Get.back();
              return KeyEventResult.handled;
            }
            return KeyEventResult.ignored;
          },
          child: TextField(
          controller: controller,
          focusNode: focus,
          autofocus: autofocus,
          textInputAction:
              onNext != null ? TextInputAction.next : TextInputAction.done,
          // the on-screen keyboard's Enter arrives here
          onEditingComplete: () => onNext != null ? onNext.requestFocus() : _save(),
          keyboardType: keyboardType,
          inputFormatters: inputFormatters,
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
        ),
      ]);
}

// ═══════════════════════════════════════════════════════════════════════════════
//  Customer History Dialog — unchanged
// ═══════════════════════════════════════════════════════════════════════════════

void _showHistoryDialog(BuildContext context, Customer customer) {
  showDialog(
      context: context, builder: (_) => _HistoryDialog(customer: customer));
}

class _HistoryDialog extends StatelessWidget {
  final Customer customer;
  _HistoryDialog({required this.customer});

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<CustomerController>();

    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        width: 600,
        constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.82),
        decoration: BoxDecoration(
            color: C.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: C.cardBorder)),
        child: Column(children: [
          Container(
            padding: const EdgeInsets.fromLTRB(20, 18, 16, 16),
            decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: C.cardBorder))),
            child: Row(children: [
              Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                      color: AppColors.primary.withOpacity(0.15),
                      shape: BoxShape.circle),
                  child: Center(
                      child: Text(customer.initials,
                          style: const TextStyle(
                              color: AppColors.primary,
                              fontSize: 14,
                              fontWeight: FontWeight.w700)))),
              const SizedBox(width: 12),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(customer.name,
                    style: TextStyle(
                        color: C.text,
                        fontSize: 15,
                        fontWeight: FontWeight.w700)),
                Text(customer.phone,
                    style: TextStyle(color: C.textSub, fontSize: 12)),
              ]),
              const Spacer(),
              _statPill('${customer.totalVisits} Visits', AppColors.primary),
              const SizedBox(width: 8),
              if (customer.kataBalance > 0)
                _statPill(
                    'Kata Rs ${_fmt(customer.kataBalance)}', AppColors.red),
              const SizedBox(width: 16),
              GestureDetector(
                  onTap: () => Get.back(),
                  child: Icon(Icons.close_rounded, color: C.textSub, size: 20)),
            ]),
          ),
          if (customer.kataBalance > 0)
            Container(
              margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                  color: AppColors.orange.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.orange.withOpacity(0.3))),
              child: Row(children: [
                Icon(Icons.warning_amber_rounded,
                    color: AppColors.orange, size: 16),
                const SizedBox(width: 8),
                Expanded(
                    child: Text(
                        'Rs ${_fmt(customer.kataBalance)} outstanding kata',
                        style: TextStyle(
                            color: AppColors.orange,
                            fontSize: 13,
                            fontWeight: FontWeight.w600))),
                GestureDetector(
                  onTap: () => _showPaymentDialog(context, customer, ctrl),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    decoration: BoxDecoration(
                        color: AppColors.green,
                        borderRadius: BorderRadius.circular(7)),
                    child: const Text('Record Payment',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600)),
                  ),
                ),
              ]),
            ),
          Expanded(
            child: FutureBuilder<List<KataPaymentModel>>(
              future: ctrl.loadTransactions(customer.id),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                      child: CircularProgressIndicator(strokeWidth: 2));
                }
                final transactions = snapshot.data ?? [];
                if (transactions.isEmpty) {
                  return Center(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const Text('📋', style: TextStyle(fontSize: 40)),
                    const SizedBox(height: 10),
                    Text('No transactions yet',
                        style: TextStyle(color: C.textSub, fontSize: 13)),
                  ]));
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: transactions.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, i) => _TransactionCard(txn: transactions[i]),
                );
              },
            ),
          ),
        ]),
      ),
    );
  }

  static Widget _statPill(String label, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: color.withOpacity(0.3))),
        child: Text(label,
            style: TextStyle(
                color: color, fontSize: 11, fontWeight: FontWeight.w600)),
      );

  static String _fmt(double v) {
    if (v >= 1000)
      return '${(v ~/ 1000)},${(v % 1000).toStringAsFixed(0).padLeft(3, '0')}';
    return v.toStringAsFixed(0);
  }
}

// ─── Quick Payment Dialog ─────────────────────────────────────────────────────

void _showPaymentDialog(
    BuildContext context, Customer customer, CustomerController ctrl) {
  final amountCtrl = TextEditingController();
  final noteCtrl = TextEditingController();
  final method = 'Cash'.obs;

  showDialog(
      context: context,
      builder: (_) => Dialog(
            backgroundColor: Colors.transparent,
            child: Container(
              width: 380,
              decoration: BoxDecoration(
                  color: C.card,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: C.cardBorder)),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(18, 16, 14, 14),
                  decoration: BoxDecoration(
                      border: Border(bottom: BorderSide(color: C.cardBorder))),
                  child: Row(children: [
                    const Icon(Icons.payments_rounded,
                        color: AppColors.green, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                        child: Text('Record Payment — ${customer.name}',
                            style: TextStyle(
                                color: C.text,
                                fontSize: 14,
                                fontWeight: FontWeight.w700))),
                    GestureDetector(
                        onTap: () => Get.back(),
                        child: Icon(Icons.close_rounded,
                            color: C.textSub, size: 18)),
                  ]),
                ),
                Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 9),
                            decoration: BoxDecoration(
                                color: AppColors.orange.withOpacity(0.08),
                                borderRadius: BorderRadius.circular(8)),
                            child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text('Outstanding Kata',
                                      style: TextStyle(
                                          color: C.textSub, fontSize: 12)),
                                  Text(
                                      'Rs ${customer.kataBalance.toStringAsFixed(0)}',
                                      style: const TextStyle(
                                          color: AppColors.orange,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700)),
                                ]),
                          ),
                          const SizedBox(height: 14),
                          Text('Amount Received (Rs)',
                              style: TextStyle(
                                  color: C.textSub,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600)),
                          const SizedBox(height: 6),
                          TextField(
                            controller: amountCtrl,
                            autofocus: true,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                  RegExp(r'[\d.]'))
                            ],
                            style: TextStyle(color: C.text, fontSize: 15),
                            decoration: InputDecoration(
                              hintText: customer.kataBalance.toStringAsFixed(0),
                              hintStyle:
                                  TextStyle(color: C.textMuted, fontSize: 15),
                              filled: true,
                              fillColor: C.bg,
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 12),
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  borderSide: BorderSide(color: C.cardBorder)),
                              enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  borderSide: BorderSide(color: C.cardBorder)),
                              focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  borderSide: const BorderSide(
                                      color: AppColors.green, width: 1.5)),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text('Payment Method',
                              style: TextStyle(
                                  color: C.textSub,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600)),
                          const SizedBox(height: 6),
                          Obx(() => Row(
                                  children: [
                                'Cash',
                                'EasyPaisa',
                                'JazzCash',
                                'Card'
                              ].map((m) {
                                final isSel = method.value == m;
                                return GestureDetector(
                                  onTap: () => method.value = m,
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 130),
                                    margin: const EdgeInsets.only(right: 6),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: isSel
                                          ? AppColors.green.withOpacity(0.15)
                                          : C.bg,
                                      borderRadius: BorderRadius.circular(7),
                                      border: Border.all(
                                          color: isSel
                                              ? AppColors.green
                                              : C.cardBorder,
                                          width: isSel ? 1.5 : 1),
                                    ),
                                    child: Text(m,
                                        style: TextStyle(
                                            color: isSel
                                                ? AppColors.green
                                                : C.textSub,
                                            fontSize: 11,
                                            fontWeight: isSel
                                                ? FontWeight.w600
                                                : FontWeight.w400)),
                                  ),
                                );
                              }).toList())),
                          const SizedBox(height: 12),
                          Text('Note (optional)',
                              style: TextStyle(
                                  color: C.textSub,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600)),
                          const SizedBox(height: 6),
                          TextField(
                            controller: noteCtrl,
                            style: TextStyle(color: C.text, fontSize: 13),
                            decoration: InputDecoration(
                              hintText: 'e.g. Partial payment',
                              hintStyle:
                                  TextStyle(color: C.textMuted, fontSize: 13),
                              filled: true,
                              fillColor: C.bg,
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 10),
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  borderSide: BorderSide(color: C.cardBorder)),
                              enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  borderSide: BorderSide(color: C.cardBorder)),
                              focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  borderSide: const BorderSide(
                                      color: AppColors.primary, width: 1.5)),
                            ),
                          ),
                          const SizedBox(height: 16),
                          GestureDetector(
                            onTap: () {
                              final amount =
                                  double.tryParse(amountCtrl.text) ?? 0;
                              if (amount <= 0) {
                                Get.snackbar('Required', 'Enter a valid amount',
                                    backgroundColor: C.card,
                                    colorText: AppColors.red);
                                return;
                              }
                              ctrl.recordPayment(customer.id, amount,
                                  method.value, noteCtrl.text.trim());
                              Get.back();
                            },
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              decoration: BoxDecoration(
                                  color: AppColors.green,
                                  borderRadius: BorderRadius.circular(10)),
                              child: const Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.check_circle_rounded,
                                        color: Colors.white, size: 18),
                                    SizedBox(width: 8),
                                    Text('Confirm Payment',
                                        style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 15,
                                            fontWeight: FontWeight.w700)),
                                  ]),
                            ),
                          ),
                        ])),
              ]),
            ),
          ));
}

// ─── Transaction card ─────────────────────────────────────────────────────────

class _TransactionCard extends StatelessWidget {
  final KataPaymentModel txn;
  _TransactionCard({required this.txn});

  static const _typeColors = {
    TransactionType.sale: Color(0xFF4F6EF7),
    TransactionType.payment: Color(0xFF00C896),
    TransactionType.kata: Color(0xFFFF8C42),
    TransactionType.refund: Color(0xFFFF4D6A),
  };
  static const _typeIcons = {
    TransactionType.sale: Icons.shopping_cart_rounded,
    TransactionType.payment: Icons.payments_rounded,
    TransactionType.kata: Icons.book_rounded,
    TransactionType.refund: Icons.undo_rounded,
  };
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
    'Dec'
  ];

  String get _typeLabel {
    switch (txn.type) {
      case TransactionType.sale:
        return 'Sale';
      case TransactionType.payment:
        return 'Payment';
      case TransactionType.kata:
        return 'Kata (Credit)';
      case TransactionType.refund:
        return 'Refund';
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _typeColors[txn.type] ?? AppColors.primary;
    final icon = _typeIcons[txn.type] ?? Icons.receipt_rounded;
    final isPayment = txn.type == TransactionType.payment;

    return Container(
      decoration: BoxDecoration(
        color: C.bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
            color:
                isPayment ? AppColors.green.withOpacity(0.25) : C.cardBorder),
      ),
      child: Column(children: [
        Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                      color: color.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(8)),
                  child: Icon(icon, size: 17, color: color)),
              const SizedBox(width: 10),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Row(children: [
                      Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                              color: color.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(4)),
                          child: Text(_typeLabel,
                              style: TextStyle(
                                  color: color,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.3))),
                      if (txn.saleId != null && txn.saleId!.isNotEmpty) ...[
                        const SizedBox(width: 7),
                        Text(txn.saleId!,
                            style: TextStyle(color: C.textMuted, fontSize: 11)),
                      ],
                    ]),
                    const SizedBox(height: 3),
                    Text(
                        '${txn.createdAt.day} ${_months[txn.createdAt.month - 1]} ${txn.createdAt.year}  ·  ${txn.paymentMethod}',
                        style: TextStyle(color: C.textSub, fontSize: 11)),
                  ])),
              Text(
                '${isPayment ? '+' : '-'} Rs ${txn.amount >= 1000 ? '${txn.amount ~/ 1000},${(txn.amount % 1000).toStringAsFixed(0).padLeft(3, '0')}' : txn.amount.toStringAsFixed(0)}',
                style: TextStyle(
                    color: isPayment ? AppColors.green : C.text,
                    fontSize: 14,
                    fontWeight: FontWeight.w700),
              ),
            ])),
        if (txn.note.isNotEmpty) ...[
          Divider(color: C.cardBorder.withOpacity(0.5), height: 1),
          Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(children: [
                Icon(Icons.notes_rounded, size: 12, color: C.textMuted),
                const SizedBox(width: 6),
                Expanded(
                    child: Text(txn.note,
                        style: TextStyle(color: C.textSub, fontSize: 11))),
              ])),
        ],
      ]),
    );
  }
}

// ─── Helpers ──────────────────────────────────────────────────────────────────

String _fmt(double v) {
  if (v >= 1000)
    return '${(v ~/ 1000)},${(v % 1000).toStringAsFixed(0).padLeft(3, '0')}';
  return v.toStringAsFixed(0);
}
