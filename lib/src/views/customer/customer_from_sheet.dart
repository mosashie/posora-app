import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:posora/src/controllers/customer_controller.dart';
import 'package:posora/src/theme/ai_app_theme.dart';

class CustomerFormSheet extends StatefulWidget {
  final Customer? customer;
  const CustomerFormSheet({super.key, this.customer});

  @override
  State<CustomerFormSheet> createState() => _CustomerFormSheetState();
}

class _CustomerFormSheetState extends State<CustomerFormSheet> {
  final ctrl = Get.find<CustomerController>();

  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _notesCtrl;
  late final TextEditingController _kataCtrl;
  bool _isActive = true;

  // Enter moves to the next box; Enter in the last one saves.
  final _nameF = FocusNode();
  final _phoneF = FocusNode();
  final _kataF = FocusNode();
  final _addrF = FocusNode();
  final _notesF = FocusNode();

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
    _isActive = c?.isActive ?? true;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _nameF.dispose();
    _phoneF.dispose();
    _kataF.dispose();
    _addrF.dispose();
    _notesF.dispose();
    _addressCtrl.dispose();
    _notesCtrl.dispose();
    _kataCtrl.dispose();
    super.dispose();
  }

  void _save() {
    if (_nameCtrl.text.trim().isEmpty) {
      Get.snackbar('Required', 'Name cannot be empty',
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
      totalSpent: widget.customer?.totalSpent ?? 0,
      totalVisits: widget.customer?.totalVisits ?? 0,
      joinedDate: widget.customer?.joinedDate ?? DateTime.now(),
      lastVisit: widget.customer?.lastVisit,
      isActive: _isActive,
      createdAt: widget.customer?.createdAt ?? DateTime.now(),
      updatedAt: DateTime.now(),
    );

    if (_isEditing) {
      ctrl.updateCustomer(updated);
    } else {
      ctrl.addCustomer(updated);
    }
    Get.back();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 480,
      constraints:
          BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.88),
      decoration: BoxDecoration(
        color: C.card,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle
          Container(
            margin: const EdgeInsets.only(top: 10),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
                color: C.cardBorder,
                borderRadius: BorderRadius.circular(2)),
          ),

          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 16, 14),
            child: Row(children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(10)),
                child: Center(
                  child: Text(
                    _isEditing ? widget.customer!.initials : '👤',
                    style: TextStyle(
                        color: AppColors.primary,
                        fontSize: _isEditing ? 14 : 20,
                        fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                _isEditing ? 'Edit Customer' : 'New Customer',
                style: TextStyle(
                    color: C.text,
                    fontSize: 17,
                    fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              GestureDetector(
                onTap: () => Get.back(),
                child: Icon(Icons.close_rounded,
                    color: C.textSub, size: 20),
              ),
            ]),
          ),
          Divider(color: C.cardBorder, height: 1),

          // Form
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Name + Phone
                  Row(children: [
                    Expanded(
                        child: _field('Full Name *', _nameCtrl,
                            hint: 'e.g. Ali Hassan',
                            focus: _nameF,
                            autofocus: !_isEditing,
                            onSubmit: (_) => _phoneF.requestFocus())),
                    const SizedBox(width: 12),
                    Expanded(
                        child: _field('Phone (optional)', _phoneCtrl,
                            hint: '03XX-XXXXXXX',
                            focus: _phoneF,
                            keyboardType: TextInputType.phone,
                            onSubmit: (_) => _kataF.requestFocus())),
                  ]),
                  const SizedBox(height: 14),

                  // Kata balance
                  Row(children: [
                    Expanded(
                        child: _field('Opening Kata Balance (Rs)', _kataCtrl,
                            hint: '0',
                            focus: _kataF,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(RegExp(r'[\d.]'))
                            ],
                            onSubmit: (_) => _addrF.requestFocus())),
                    const SizedBox(width: 12),
                    const Expanded(child: SizedBox.shrink()),
                  ]),
                  const SizedBox(height: 14),

                  // Address
                  _field('Address (optional)', _addressCtrl,
                      hint: 'Street, Area, City',
                      maxLines: 2,
                      focus: _addrF,
                      onSubmit: (_) => _notesF.requestFocus()),
                  const SizedBox(height: 14),

                  // Notes
                  _field('Notes (optional)', _notesCtrl,
                      hint: 'Internal notes about this customer...',
                      maxLines: 2,
                      focus: _notesF,
                      action: TextInputAction.done,
                      onSubmit: (_) => _save()),
                  const SizedBox(height: 14),

                  // Active toggle
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: C.bg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: C.cardBorder),
                    ),
                    child: Row(children: [
                      Icon(Icons.person_rounded,
                          color: C.textSub, size: 16),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Active Customer',
                                  style: TextStyle(
                                      color: C.text,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500)),
                              Text('Inactive customers are hidden from POS',
                                  style: TextStyle(
                                      color: C.textSub,
                                      fontSize: 11)),
                            ]),
                      ),
                      Switch(
                        value: _isActive,
                        onChanged: (v) => setState(() => _isActive = v),
                        activeColor: AppColors.green,
                        inactiveTrackColor: C.cardBorder,
                      ),
                    ]),
                  ),
                ],
              ),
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
                      border: Border.all(color: AppColors.red.withOpacity(0.3)),
                    ),
                    child: Row(children: [
                      Icon(Icons.delete_outline_rounded,
                          color: AppColors.red, size: 16),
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
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.check_rounded,
                              color: Colors.white, size: 16),
                          const SizedBox(width: 6),
                          Text(
                            _isEditing ? 'Save Changes' : 'Add Customer',
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 14),
                          ),
                        ]),
                  ),
                ),
              ),
            ]),
          ),
        ],
      ),
    );
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    String hint = '',
    TextInputType keyboardType = TextInputType.text,
    List<TextInputFormatter>? inputFormatters,
    int maxLines = 1,
    required FocusNode focus,
    bool autofocus = false,
    TextInputAction action = TextInputAction.next,
    required void Function(String) onSubmit,
  }) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: TextStyle(
                  color: C.textSub,
                  fontSize: 11,
                  fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          // Enter = next box (last box = save), also in the 2-line boxes
          // (Shift+Enter makes a new line there). Esc closes the form.
          Focus(
            canRequestFocus: false,
            skipTraversal: true,
            onKeyEvent: (n, e) {
              if (e is! KeyDownEvent) return KeyEventResult.ignored;
              final k = e.logicalKey;
              if ((k == LogicalKeyboardKey.enter ||
                      k == LogicalKeyboardKey.numpadEnter) &&
                  !(maxLines > 1 && HardwareKeyboard.instance.isShiftPressed)) {
                onSubmit(controller.text);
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
            keyboardType: keyboardType,
            textInputAction: maxLines > 1 ? TextInputAction.newline : action,
            onEditingComplete: maxLines > 1 ? null : () => onSubmit(controller.text),
            inputFormatters: inputFormatters,
            maxLines: maxLines,
            style: TextStyle(color: C.text, fontSize: 13),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle:
                  TextStyle(color: C.textMuted, fontSize: 13),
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
        ],
      );
}
