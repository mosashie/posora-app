import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import 'package:posora/src/controllers/pos_controller.dart';
import 'package:posora/src/controllers/product_controller.dart';
import 'package:posora/src/controllers/settings_controller.dart';
import 'package:posora/src/models/app_models.dart';

import 'package:posora/src/theme/ai_app_theme.dart';
import 'package:posora/src/utils/scanner_services.dart';

class ProductFormSheet extends StatefulWidget {
  final ProductModel? product;
  const ProductFormSheet({super.key, this.product});

  @override
  State<ProductFormSheet> createState() => _ProductFormSheetState();
}

class _ProductFormSheetState extends State<ProductFormSheet> {
  final ctrl = Get.find<ProductsController>();

  late final TextEditingController _nameCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _costCtrl;
  late final TextEditingController _stockCtrl;
  late final TextEditingController _barcodeCtrl;
  late final TextEditingController _alertCtrl;

  final _barcodeFocus = FocusNode();

  // Enter-key navigation: name → price → cost → stock → low-stock → barcode.
  // Enter on the LAST field (barcode) saves the product.
  final _nameFocus = FocusNode();
  final _priceFocus = FocusNode();
  final _costFocus = FocusNode();
  final _stockFocus = FocusNode();
  final _alertFocus = FocusNode();

  /// When a barcode scanner just typed into the barcode field, ignore the
  /// Enter it sends so a scan never saves the product by accident.
  DateTime? _lastScanAt;
  String _selectedCategoryId = '';
  String _selectedEmoji = '📦';
  String _selectedUnit = 'pcs';
  bool _isActive = true;
  DateTime? _expiryDate; // ← expiry date

  bool get _isEditing => widget.product != null;

  // ← NEW: units sold by weight/volume allow fractional quantities in POS
  static const _weightedUnits = {'kg', 'g', 'liter', 'ml', 'meter', 'gaz'};
  bool get _isWeighted => _weightedUnits.contains(_selectedUnit);

  // Units for THIS store type come first (fabric: meter, gaz, pcs …).
  late final List<String> _units;
  final _emojis = [
    '📦',
    '🍚',
    '🫙',
    '🌾',
    '🍬',
    '🧂',
    '🥤',
    '💧',
    '🥛',
    '🍊',
    '🍟',
    '🥔',
    '🌽',
    '🍪',
    '🧴',
    '🧼',
    '🦷',
    '🧃',
    '🍫',
    '🥩',
    '🧅',
    '🧄',
    '🍅',
    '🫐',
    '🍋',
    '🥚',
    '🧈',
    '🫒',
    '🍞',
    '🧀',
  ];

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    _nameCtrl = TextEditingController(text: p?.name ?? '');
    _priceCtrl = TextEditingController(
        text: p != null ? p.price.toStringAsFixed(0) : '');
    _costCtrl = TextEditingController(
        text:
            p != null && p.costPrice > 0 ? p.costPrice.toStringAsFixed(0) : '');
    // ← CHANGED: stock is a double now — fmtQty prints "19.5" not "19.500"
    _stockCtrl = TextEditingController(text: p != null ? fmtQty(p.stock) : '0');
    _barcodeCtrl = TextEditingController(text: p?.barcode ?? '');
    _alertCtrl =
        TextEditingController(text: p?.lowStockAlert.toString() ?? '5');
    _selectedCategoryId = p?.categoryId ??
        (ctrl.categories.isNotEmpty ? ctrl.categories.first.id : '');
    _selectedEmoji = p?.emoji ?? '📦';
    final profileUnits = Get.find<SettingsController>().profile.suggestedUnits;
    const baseUnits = ['pcs', 'kg', 'g', 'liter', 'ml', 'dozen', 'pack', 'box'];
    final units = <String>[
      ...profileUnits,
      ...baseUnits.where((u) => !profileUnits.contains(u)),
    ];
    if (p != null && !units.contains(p.unit)) units.add(p.unit);
    _units = units;
    _selectedUnit = p?.unit ?? units.first;
    _isActive = p?.isActive ?? true;

    // Entering a numeric box selects its text, so typing replaces the "0".
    for (final pair in <(FocusNode, TextEditingController)>[
      (_priceFocus, _priceCtrl),
      (_costFocus, _costCtrl),
      (_stockFocus, _stockCtrl),
      (_alertFocus, _alertCtrl),
    ]) {
      pair.$1.addListener(() {
        if (pair.$1.hasFocus) {
          pair.$2.selection =
              TextSelection(baseOffset: 0, extentOffset: pair.$2.text.length);
        }
      });
    }
    _expiryDate = p?.expiryDate;

    // Scanner on barcode field focus
    _barcodeFocus.addListener(() {
      if (_barcodeFocus.hasFocus) {
        ScannerService.to.setListener((barcode) {
          _lastScanAt = DateTime.now();
          setState(() => _barcodeCtrl.text = barcode);
        });
      } else {
        _restorePosScanner();
      }
    });
  }

  void _restorePosScanner() {
    try {
      ScannerService.to.setListener(Get.find<PosController>().onScanResult);
    } catch (_) {
      ScannerService.to.setListener(null);
    }
  }

  @override
  void dispose() {
    _restorePosScanner();
    _barcodeFocus.dispose();
    _nameFocus.dispose();
    _priceFocus.dispose();
    _costFocus.dispose();
    _stockFocus.dispose();
    _alertFocus.dispose();
    _nameCtrl.dispose();
    _priceCtrl.dispose();
    _costCtrl.dispose();
    _stockCtrl.dispose();
    _barcodeCtrl.dispose();
    _alertCtrl.dispose();
    super.dispose();
  }

  bool _isExpiringSoon(DateTime date) =>
      date.difference(DateTime.now()).inDays <= 5 &&
      !date.isBefore(DateTime.now());

  bool _isExpired(DateTime date) => date.isBefore(DateTime.now());

  Color _expiryColor(DateTime date) {
    if (_isExpired(date)) return AppColors.red;
    if (_isExpiringSoon(date)) return AppColors.orange;
    return AppColors.green;
  }

  String _fmtDate(DateTime d) {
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

  Future<void> _pickExpiryDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _expiryDate ?? DateTime.now().add(const Duration(days: 30)),
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime(2100),
      builder: (_, child) => Theme(
        data: ThemeData.dark().copyWith(
            colorScheme: const ColorScheme.dark(primary: AppColors.primary)),
        child: child!,
      ),
    );
    if (picked != null) setState(() => _expiryDate = picked);
  }

  void _save() {
    if (_nameCtrl.text.trim().isEmpty) {
      Get.snackbar('Required', 'Product name cannot be empty',
          backgroundColor: C.card, colorText: AppColors.red);
      return;
    }
    if (_priceCtrl.text.trim().isEmpty) {
      Get.snackbar('Required', 'Selling price cannot be empty',
          backgroundColor: C.card, colorText: AppColors.red);
      return;
    }
    if (_selectedCategoryId.isEmpty) {
      Get.snackbar('Required', 'Please select a category',
          backgroundColor: C.card, colorText: AppColors.red);
      return;
    }

    final now = DateTime.now();
    final model = ProductModel(
      id: _isEditing ? widget.product!.id : ctrl.generateId(),
      name: _nameCtrl.text.trim(),
      categoryId: _selectedCategoryId,
      price: double.tryParse(_priceCtrl.text) ?? 0,
      costPrice: double.tryParse(_costCtrl.text) ?? 0,
      // ← CHANGED: was int.tryParse — stock supports 19.5 kg now
      stock: double.tryParse(_stockCtrl.text) ?? 0,
      lowStockAlert: int.tryParse(_alertCtrl.text) ?? 5,
      emoji: _selectedEmoji,
      isActive: _isActive,
      barcode: _barcodeCtrl.text.trim(),
      unit: _selectedUnit,
      expiryDate: _expiryDate,
      createdAt: widget.product?.createdAt ?? now,
      updatedAt: now,
    );

    if (_isEditing)
      ctrl.updateProduct(model);
    else
      ctrl.addProduct(model);
    Get.back();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 520,
      constraints:
          BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9),
      decoration: BoxDecoration(
        color: C.card,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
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
            Text(_selectedEmoji, style: const TextStyle(fontSize: 24)),
            const SizedBox(width: 10),
            Text(_isEditing ? 'Edit Product' : 'Add New Product',
                style: TextStyle(
                    color: C.text,
                    fontSize: 17,
                    fontWeight: FontWeight.w700)),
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
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              // Emoji
              _label('Icon'),
              const SizedBox(height: 8),
              SizedBox(
                height: 48,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _emojis.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 6),
                  itemBuilder: (_, i) {
                    final e = _emojis[i];
                    final sel = _selectedEmoji == e;
                    return GestureDetector(
                      onTap: () => setState(() => _selectedEmoji = e),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: sel
                              ? AppColors.primary.withOpacity(0.15)
                              : C.bg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                              color: sel
                                  ? AppColors.primary
                                  : C.cardBorder,
                              width: sel ? 1.5 : 1),
                        ),
                        child: Center(
                            child:
                                Text(e, style: const TextStyle(fontSize: 22))),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 18),

              // Name
              _label('Product Name *'),
              const SizedBox(height: 6),
              _field(_nameCtrl,
                  hint: 'e.g. Basmati Rice 1kg',
                  focus: _nameFocus,
                  next: _priceFocus,
                  autofocus: !_isEditing),
              const SizedBox(height: 14),

              // Category
              _label('Category *'),
              const SizedBox(height: 6),
              Obx(() => Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: ctrl.categories.map((cat) {
                      final sel = _selectedCategoryId == cat.id;
                      return GestureDetector(
                        onTap: () =>
                            setState(() => _selectedCategoryId = cat.id),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 7),
                          decoration: BoxDecoration(
                            color: sel
                                ? AppColors.primary.withOpacity(0.15)
                                : C.bg,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                                color: sel
                                    ? AppColors.primary
                                    : C.cardBorder,
                                width: sel ? 1.5 : 1),
                          ),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Text(cat.emoji,
                                style: const TextStyle(fontSize: 14)),
                            const SizedBox(width: 6),
                            Text(cat.name,
                                style: TextStyle(
                                    color: sel
                                        ? AppColors.primary
                                        : C.textSub,
                                    fontSize: 12,
                                    fontWeight: sel
                                        ? FontWeight.w600
                                        : FontWeight.w400)),
                          ]),
                        ),
                      );
                    }).toList(),
                  )),
              const SizedBox(height: 14),

              // Price + Cost
              // ← CHANGED: label says "per kg" when a weighted unit is picked
              Row(children: [
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _label(_isWeighted
                            ? 'Selling Price (Rs per $_selectedUnit) *'
                            : 'Selling Price (Rs) *'),
                        const SizedBox(height: 6),
                        _field(_priceCtrl,
                            hint: '0',
                            numeric: true,
                            focus: _priceFocus,
                            next: _costFocus),
                      ]),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _label(_isWeighted
                            ? 'Cost Price (Rs per $_selectedUnit)'
                            : 'Cost Price (Rs)'),
                        const SizedBox(height: 6),
                        _field(_costCtrl,
                            hint: '0 (optional)',
                            numeric: true,
                            focus: _costFocus,
                            next: _stockFocus),
                      ]),
                ),
              ]),

              // Margin preview
              ValueListenableBuilder(
                valueListenable: _priceCtrl,
                builder: (_, __, ___) => ValueListenableBuilder(
                  valueListenable: _costCtrl,
                  builder: (_, __, ___) {
                    final price = double.tryParse(_priceCtrl.text) ?? 0;
                    final cost = double.tryParse(_costCtrl.text) ?? 0;
                    if (price <= 0 || cost <= 0) {
                      return const SizedBox(height: 14);
                    }
                    final margin = (price - cost) / price * 100;
                    return Padding(
                      padding: const EdgeInsets.only(top: 8, bottom: 6),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.green.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '📈 Margin: ${margin.toStringAsFixed(1)}%  ·  '
                          'Profit: Rs ${(price - cost).toStringAsFixed(0)} per $_selectedUnit',
                          style: const TextStyle(
                              color: AppColors.green, fontSize: 11),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),

              // Stock + Unit
              Row(children: [
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _label(_isWeighted
                            ? 'Stock ($_selectedUnit)'
                            : 'Stock Quantity'),
                        const SizedBox(height: 6),
                        // ← CHANGED: isInt removed so 19.5 kg can be entered
                        _field(_stockCtrl,
                            hint: '0',
                            numeric: true,
                            focus: _stockFocus,
                            next: _alertFocus),
                      ]),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _label('Unit'),
                        const SizedBox(height: 6),
                        _dropdown(
                            value: _selectedUnit,
                            items: _units,
                            onChanged: (v) =>
                                setState(() => _selectedUnit = v!)),
                      ]),
                ),
              ]),

              // ← NEW: explains what picking a weighted unit does in the POS
              if (_isWeighted)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withOpacity(0.06),
                      borderRadius: BorderRadius.circular(6),
                      border:
                          Border.all(color: AppColors.primary.withOpacity(0.2)),
                    ),
                    child: Row(children: [
                      const Icon(Icons.scale_rounded,
                          size: 13, color: AppColors.primary),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          'Sold by $_selectedUnit — the POS will ask for the '
                          'quantity or amount (e.g. 2.5 $_selectedUnit, or Rs 200 worth).',
                          style: TextStyle(
                              color: C.textSub, fontSize: 11),
                        ),
                      ),
                    ]),
                  ),
                ),
              const SizedBox(height: 14),

              // Low stock + Barcode
              Row(children: [
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _label('Low Stock Alert'),
                        const SizedBox(height: 6),
                        _field(_alertCtrl,
                            hint: '5',
                            numeric: true,
                            isInt: true,
                            focus: _alertFocus,
                            next: _barcodeFocus),
                      ]),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _label('Barcode (scan or type)'),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _barcodeCtrl,
                          focusNode: _barcodeFocus,
                          textInputAction: TextInputAction.done,
                          // Enter on the last field saves — but not the Enter
                          // a barcode scanner sends right after a scan.
                          onSubmitted: (_) {
                            final t = _lastScanAt;
                            if (t != null &&
                                DateTime.now().difference(t) <
                                    const Duration(milliseconds: 700)) {
                              return;
                            }
                            _save();
                          },
                          style: TextStyle(
                              color: C.text, fontSize: 13),
                          decoration: InputDecoration(
                            hintText: 'Scan or type barcode',
                            hintStyle: TextStyle(
                                color: C.textMuted, fontSize: 13),
                            prefixIcon: Icon(
                                Icons.qr_code_scanner_rounded,
                                size: 16,
                                color: C.textSub),
                            filled: true,
                            fillColor: C.bg,
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(
                                    color: C.cardBorder)),
                            enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(
                                    color: C.cardBorder)),
                            focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: const BorderSide(
                                    color: AppColors.green, width: 1.5)),
                          ),
                        ),
                      ]),
                ),
              ]),
              const SizedBox(height: 14),

              // ── EXPIRY DATE ──────────────────────────────────────────────
              _label('Expiry Date (optional)'),
              const SizedBox(height: 6),
              GestureDetector(
                onTap: _pickExpiryDate,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: C.bg,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: _expiryDate != null
                          ? _expiryColor(_expiryDate!).withOpacity(0.6)
                          : C.cardBorder,
                      width: _expiryDate != null ? 1.5 : 1,
                    ),
                  ),
                  child: Row(children: [
                    Icon(Icons.calendar_month_rounded,
                        size: 16,
                        color: _expiryDate != null
                            ? _expiryColor(_expiryDate!)
                            : C.textSub),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _expiryDate != null
                                  ? _fmtDate(_expiryDate!)
                                  : 'Set expiry date',
                              style: TextStyle(
                                color: _expiryDate != null
                                    ? _expiryColor(_expiryDate!)
                                    : C.textMuted,
                                fontSize: 13,
                                fontWeight: _expiryDate != null
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                              ),
                            ),
                            if (_expiryDate != null) ...[
                              const SizedBox(height: 2),
                              Text(
                                _isExpired(_expiryDate!)
                                    ? '❌ This product has expired'
                                    : _isExpiringSoon(_expiryDate!)
                                        ? '⚠️ Expires in ${_expiryDate!.difference(DateTime.now()).inDays} days'
                                        : '✅ ${_expiryDate!.difference(DateTime.now()).inDays} days remaining',
                                style: TextStyle(
                                    color: _expiryColor(_expiryDate!),
                                    fontSize: 11),
                              ),
                            ],
                          ]),
                    ),
                    if (_expiryDate != null)
                      GestureDetector(
                        onTap: () => setState(() => _expiryDate = null),
                        child: Icon(Icons.close_rounded,
                            size: 16, color: C.textSub),
                      ),
                    if (_expiryDate == null)
                      Icon(Icons.chevron_right_rounded,
                          size: 16, color: C.textSub),
                  ]),
                ),
              ),
              const SizedBox(height: 14),

              // Active toggle
              GestureDetector(
                onTap: () => setState(() => _isActive = !_isActive),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: C.bg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: C.cardBorder),
                  ),
                  child: Row(children: [
                    Icon(Icons.visibility_rounded,
                        color: C.textSub, size: 16),
                    const SizedBox(width: 10),
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Text('Active in POS',
                              style: TextStyle(
                                  color: C.text,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500)),
                          Text("Inactive products won't show in POS",
                              style: TextStyle(
                                  color: C.textSub,
                                  fontSize: 11)),
                        ])),
                    Switch(
                      value: _isActive,
                      onChanged: (v) => setState(() => _isActive = v),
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
                  ctrl.deleteProduct(widget.product!.id);
                  Get.back();
                },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
              flex: 2,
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
                          _isEditing ? 'Save Changes' : 'Add Product',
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
      ]),
    );
  }

  Widget _label(String t) => Text(t,
      style: TextStyle(
          color: C.textSub,
          fontSize: 11,
          fontWeight: FontWeight.w600));

  Widget _field(
    TextEditingController c, {
    String hint = '',
    bool numeric = false,
    bool isInt = false,
    FocusNode? focus,
    FocusNode? next, // Enter moves here; null = last field → onDone
    VoidCallback? onDone,
    bool autofocus = false,
  }) =>
      TextField(
        controller: c,
        focusNode: focus,
        autofocus: autofocus,
        textInputAction:
            next != null ? TextInputAction.next : TextInputAction.done,
        onSubmitted: (_) {
          if (next != null) {
            next.requestFocus();
          } else {
            onDone?.call();
          }
        },
        keyboardType: numeric
            ? (isInt
                ? TextInputType.number
                : const TextInputType.numberWithOptions(decimal: true))
            : TextInputType.text,
        // ← CHANGED: decimal fields now restrict input to digits and one dot
        inputFormatters: !numeric
            ? null
            : isInt
                ? [FilteringTextInputFormatter.digitsOnly]
                : [FilteringTextInputFormatter.allow(RegExp(r'[\d.]'))],
        onChanged: (_) => setState(() {}),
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
      );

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
                .map((u) => DropdownMenuItem(value: u, child: Text(u)))
                .toList(),
            onChanged: onChanged,
          ),
        ),
      );
}
