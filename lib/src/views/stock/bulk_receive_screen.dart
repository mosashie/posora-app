// lib/src/views/stock/bulk_receive_screen.dart
//
// Bulk Stock Receiving — receive a whole shipment of shoes from ONE screen:
//   cartons → articles → colours → size/quantity grid
// then Review & Save once: products are created / topped up, stock movements
// are recorded and barcode labels (one per pair) are ready to print.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import 'package:posora/src/controllers/bulk_receive_controller.dart';
import 'package:posora/src/controllers/product_controller.dart';
import 'package:posora/src/controllers/supplier_controller.dart';
import 'package:posora/src/models/receiving_models.dart';
import 'package:posora/src/theme/ai_app_theme.dart';

import 'package:posora/src/views/stock/receipt_history_dialog.dart';
import 'package:posora/src/views/stock/stock_ui.dart';
import 'package:posora/src/views/widget/colour_autocomplete.dart';
import 'package:posora/src/views/widget/key_nav_scope.dart';

class BulkReceiveScreen extends StatelessWidget {
  const BulkReceiveScreen({super.key});

  BulkReceiveController get _ctrl => Get.isRegistered<BulkReceiveController>()
      ? Get.find<BulkReceiveController>()
      : Get.put(BulkReceiveController(), permanent: true);

  @override
  Widget build(BuildContext context) {
    final ctrl = _ctrl;
    return Scaffold(
      backgroundColor: C.bg,
      body: SafeArea(
        child: Column(children: [
          _Header(ctrl: ctrl),
          Divider(height: 1, color: C.cardBorder),
          Expanded(
            child: LayoutBuilder(builder: (context, box) {
              final wide = box.maxWidth >= 1000;
              final form = _FormList(ctrl: ctrl);
              if (wide) {
                return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: form),
                      Container(
                        width: 300,
                        margin: const EdgeInsets.fromLTRB(0, 16, 16, 16),
                        child: SingleChildScrollView(
                            child: _SummaryPanel(ctrl: ctrl)),
                      ),
                    ]);
              }
              return Column(children: [
                Expanded(child: form),
                Divider(height: 1, color: C.cardBorder),
                _SummaryBar(ctrl: ctrl),
              ]);
            }),
          ),
        ]),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Header
// ─────────────────────────────────────────────────────────────────────────────

class _Header extends StatelessWidget {
  final BulkReceiveController ctrl;
  const _Header({required this.ctrl});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 20, 10),
      child: Row(children: [
        IconButton(
          onPressed: () => Get.back(),
          icon: Icon(Icons.arrow_back_rounded, color: C.text),
        ),
        const SizedBox(width: 4),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Receive Stock',
                style: TextStyle(
                    color: C.text, fontSize: 19, fontWeight: FontWeight.w800)),
            Text(
                'Enter a whole shipment once — products, stock and labels are done together',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: C.textSub, fontSize: 12)),
          ]),
        ),
        const SizedBox(width: 12),
        sButton('Past receipts', () => showReceiptHistoryDialog(),
            icon: Icons.history_rounded),
      ]),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Left: shipment + cartons
// ─────────────────────────────────────────────────────────────────────────────

class _FormList extends StatelessWidget {
  final BulkReceiveController ctrl;
  const _FormList({required this.ctrl});

  @override
  Widget build(BuildContext context) {
    return KeyNavScope(
        child: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _ShipmentCard(ctrl: ctrl),
        const SizedBox(height: 14),
        Obx(() => Column(children: [
              for (var i = 0; i < ctrl.cartons.length; i++) ...[
                _CartonCard(
                    key: ValueKey(ctrl.cartons[i].id),
                    ctrl: ctrl,
                    carton: ctrl.cartons[i],
                    index: i),
                const SizedBox(height: 14),
              ],
            ])),
        Align(
          alignment: Alignment.centerLeft,
          child: sButton('Add another carton', ctrl.addCarton,
              icon: Icons.add_box_rounded, color: AppColors.primary),
        ),
        const SizedBox(height: 40),
      ],
    ));
  }
}

class _ShipmentCard extends StatelessWidget {
  final BulkReceiveController ctrl;
  const _ShipmentCard({required this.ctrl});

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

  Future<void> _pickDate(BuildContext context) async {
    final d = await showDatePicker(
      context: context,
      initialDate: ctrl.receiveDate.value,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
      builder: (_, child) => Theme(
        data: ThemeData.dark().copyWith(
            colorScheme: const ColorScheme.dark(primary: AppColors.primary)),
        child: child!,
      ),
    );
    if (d != null) ctrl.receiveDate.value = d;
  }

  Widget _tf(BuildContext ctx, TextEditingController c, String label,
          String hint) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        sLabel(label),
        TextField(
          controller: c,
          textInputAction: TextInputAction.next,
          onEditingComplete: () {},
          onSubmitted: (_) => focusNextOnce(ctx),
          style: TextStyle(color: C.text, fontSize: 13),
          decoration: sDeco(hint: hint),
        ),
      ]);

  @override
  Widget build(BuildContext context) {
    final sup = Get.find<SupplierController>();
    return sCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.local_shipping_rounded,
              color: AppColors.primary, size: 18),
          const SizedBox(width: 8),
          Text('Shipment',
              style: TextStyle(
                  color: C.text, fontSize: 14, fontWeight: FontWeight.w700)),
          const Spacer(),
          Obx(() {
            ctrl.tick.value;
            final n = ctrl.cartons.length;
            return Text('$n carton${n == 1 ? '' : 's'} in this shipment',
                style: TextStyle(
                    color: C.textSub,
                    fontSize: 12,
                    fontWeight: FontWeight.w600));
          }),
        ]),
        const SizedBox(height: 12),
        Wrap(spacing: 12, runSpacing: 12, children: [
          SizedBox(
            width: 250,
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              sLabel('Supplier'),
              Obx(() {
                final list = sup.suppliers.where((s) => s.isActive).toList();
                final cur = ctrl.supplierId.value;
                final valid = list.any((s) => s.id == cur);
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                      color: C.bg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: C.cardBorder)),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String?>(
                      value: valid ? cur : null,
                      isExpanded: true,
                      dropdownColor: C.card,
                      style: TextStyle(color: C.text, fontSize: 13),
                      hint: Text('No supplier / cash purchase',
                          style: TextStyle(color: C.textMuted, fontSize: 13)),
                      items: [
                        DropdownMenuItem<String?>(
                            value: null,
                            child: Text('No supplier / cash purchase',
                                style: TextStyle(color: C.textSub))),
                        for (final s in list)
                          DropdownMenuItem<String?>(
                              value: s.id, child: Text(s.name)),
                      ],
                      onChanged: (v) {
                        ctrl.supplierId.value = v;
                        if (v == null) ctrl.addToSupplier.value = false;
                      },
                    ),
                  ),
                );
              }),
            ]),
          ),
          SizedBox(
              width: 200,
              child: _tf(context, ctrl.invoiceCtrl, 'Supplier invoice no.',
                  'e.g. INV-2041')),
          SizedBox(
            width: 170,
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              sLabel('Receiving date'),
              GestureDetector(
                onTap: () => _pickDate(context),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                  decoration: BoxDecoration(
                      color: C.bg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: C.cardBorder)),
                  child: Row(children: [
                    Icon(Icons.calendar_month_rounded,
                        size: 15, color: C.textSub),
                    const SizedBox(width: 8),
                    Obx(() {
                      final d = ctrl.receiveDate.value;
                      return Text('${d.day} ${_months[d.month - 1]} ${d.year}',
                          style: TextStyle(color: C.text, fontSize: 13));
                    }),
                  ]),
                ),
              ),
            ]),
          ),
          SizedBox(
              width: 200,
              child: _tf(context, ctrl.warehouseCtrl, 'Store / warehouse',
                  'Main Store')),
        ]),
        const SizedBox(height: 12),
        _tf(context, ctrl.notesCtrl, 'Notes', 'Optional'),
        Obx(() => ctrl.supplierId.value == null
            ? const SizedBox.shrink()
            : Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(children: [
                  Checkbox(
                    value: ctrl.addToSupplier.value,
                    activeColor: AppColors.primary,
                    onChanged: (v) => ctrl.addToSupplier.value = v ?? false,
                  ),
                  Expanded(
                    child: Text(
                        'Add this purchase to the supplier\'s balance (we owe them)',
                        style: TextStyle(color: C.text, fontSize: 13)),
                  ),
                ]),
              )),
      ]),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Carton
// ─────────────────────────────────────────────────────────────────────────────

class _CartonCard extends StatelessWidget {
  final BulkReceiveController ctrl;
  final DraftCarton carton;
  final int index;
  const _CartonCard(
      {super.key,
      required this.ctrl,
      required this.carton,
      required this.index});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final closed = ctrl.collapsed[carton.id] == true;
      return Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: C.card.withOpacity(0.5),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.primary.withOpacity(0.35)),
        ),
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            // hide / show the details of this carton
            Tooltip(
              message: closed ? 'Show details' : 'Hide details',
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => ctrl.toggleCarton(carton),
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: Icon(
                      closed
                          ? Icons.keyboard_arrow_down_rounded
                          : Icons.keyboard_arrow_up_rounded,
                      color: AppColors.primary,
                      size: 26),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(8)),
              child: Text('CARTON ${index + 1}',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: 12),
            Obx(() {
              ctrl.tick.value;
              final pairs =
                  carton.articles.fold<int>(0, (s, a) => s + a.totalQty);
              return Text(
                  '${carton.articles.length} article${carton.articles.length == 1 ? '' : 's'} · $pairs pairs',
                  style: TextStyle(color: C.textSub, fontSize: 12));
            }),
            const Spacer(),
            if (closed)
              TextButton(
                  onPressed: () => ctrl.toggleCarton(carton),
                  child: const Text('Show details')),
            if (ctrl.cartons.length > 1)
              IconButton(
                tooltip: 'Remove carton',
                onPressed: () => ctrl.removeCarton(carton),
                icon: const Icon(Icons.delete_outline_rounded,
                    color: AppColors.red, size: 20),
              ),
          ]),
          if (closed)
            // one line per article while the details are hidden
            Padding(
              padding: const EdgeInsets.only(top: 8, left: 4),
              child: Obx(() {
                ctrl.tick.value;
                return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final a in carton.articles)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Text(
                              '${a.articleNo.isEmpty ? 'Article' : a.articleNo}'
                              '${a.baseName.isEmpty || a.baseName == a.articleNo ? '' : '  ·  ${a.baseName}'}'
                              '  ·  ${a.colours.where((c) => c.name.trim().isNotEmpty).length} colours'
                              '  ·  ${a.totalQty} pairs',
                              style:
                                  TextStyle(color: C.textSub, fontSize: 12.5)),
                        ),
                    ]);
              }),
            )
          else ...[
            const SizedBox(height: 12),
            for (var i = 0; i < carton.articles.length; i++) ...[
              _ArticleCard(
                  key: ValueKey(carton.articles[i].id),
                  ctrl: ctrl,
                  carton: carton,
                  article: carton.articles[i],
                  number: i + 1),
              const SizedBox(height: 12),
            ],
            sButton('Add article', () => ctrl.addArticle(carton),
                icon: Icons.add_rounded, color: AppColors.primary),
          ],
        ]),
      );
    });
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Article (details + colours × sizes grid)
// ─────────────────────────────────────────────────────────────────────────────

class _ArticleCard extends StatefulWidget {
  final BulkReceiveController ctrl;
  final DraftCarton carton;
  final DraftArticle article;
  final int number;
  const _ArticleCard(
      {super.key,
      required this.ctrl,
      required this.carton,
      required this.article,
      required this.number});

  @override
  State<_ArticleCard> createState() => _ArticleCardState();
}

class _ArticleCardState extends State<_ArticleCard> {
  late final TextEditingController _no;
  late final TextEditingController _name;
  late final TextEditingController _brand;
  late final TextEditingController _cost;
  late final TextEditingController _price;
  late final TextEditingController _sizes;

  DraftArticle get a => widget.article;
  BulkReceiveController get ctrl => widget.ctrl;

  static String _num(double v) =>
      v <= 0 ? '' : (v == v.roundToDouble() ? v.toInt().toString() : '$v');

  @override
  void initState() {
    super.initState();
    _no = TextEditingController(text: a.articleNo);
    _name = TextEditingController(text: a.name);
    _brand = TextEditingController(text: a.brand);
    _cost = TextEditingController(text: _num(a.cost));
    _price = TextEditingController(text: _num(a.price));
    _sizes = TextEditingController(text: a.sizes.join(','));
  }

  @override
  void dispose() {
    for (final c in [_no, _name, _brand, _cost, _price, _sizes]) {
      c.dispose();
    }
    super.dispose();
  }

  void _applySizes(String raw) {
    final list = parseSizeList(raw);
    _sizes.text = list.join(',');
    ctrl.setSizes(a, list);
  }

  Widget _field(String label, TextEditingController c, String hint,
      void Function(String) onChanged,
      {bool numeric = false}) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      sLabel(label),
      TextField(
        controller: c,
        textInputAction: TextInputAction.next,
        // The framework's own "next" + ours moved TWICE and skipped a box.
        onEditingComplete: () {},
        onSubmitted: (_) => focusNextOnce(context),
        keyboardType: numeric
            ? const TextInputType.numberWithOptions(decimal: true)
            : TextInputType.text,
        inputFormatters: numeric
            ? [FilteringTextInputFormatter.allow(RegExp(r'[\d.]'))]
            : null,
        onChanged: (v) {
          onChanged(v);
          ctrl.touch();
        },
        style: TextStyle(color: C.text, fontSize: 13),
        decoration: sDeco(hint: hint),
      ),
    ]);
  }

  /// Dropdown with keyboard: the ring shows where you are, the arrows change
  /// the choice (it is shown in the box at once), Enter goes to the next box.
  /// Space / a click still opens the full list.
  KeyEventResult _dropdownKey<T>(KeyEvent e, T? value,
      List<DropdownMenuItem<T>> items, void Function(T?) onChanged) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    final hw = HardwareKeyboard.instance;
    if (hw.isShiftPressed ||
        hw.isControlPressed ||
        hw.isMetaPressed ||
        hw.isAltPressed) {
      return KeyEventResult.ignored;
    }
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.numpadEnter) {
      focusNextOnce(context);
      return KeyEventResult.handled;
    }
    final back =
        k == LogicalKeyboardKey.arrowUp || k == LogicalKeyboardKey.arrowLeft;
    final fwd =
        k == LogicalKeyboardKey.arrowDown || k == LogicalKeyboardKey.arrowRight;
    if (!back && !fwd) return KeyEventResult.ignored;
    final i = items.indexWhere((x) => x.value == value);
    final j = back ? i - 1 : i + 1;
    if (items.isNotEmpty && j >= 0 && j < items.length) {
      onChanged(items[j].value);
    } else {
      // past the first / last choice → go to the neighbouring box
      final dir = k == LogicalKeyboardKey.arrowUp
          ? TraversalDirection.up
          : k == LogicalKeyboardKey.arrowDown
              ? TraversalDirection.down
              : k == LogicalKeyboardKey.arrowLeft
                  ? TraversalDirection.left
                  : TraversalDirection.right;
      FocusManager.instance.primaryFocus?.focusInDirection(dir);
    }
    return KeyEventResult.handled;
  }

  Widget _dropdown<T>(String label, T? value, List<DropdownMenuItem<T>> items,
      void Function(T?) onChanged) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      sLabel(label),
      FocusRing(
        onKeyEvent: (_, e) => _dropdownKey<T>(e, value, items, onChanged),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
              color: C.bg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: C.cardBorder)),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<T>(
              value: value,
              isExpanded: true,
              dropdownColor: C.card,
              style: TextStyle(color: C.text, fontSize: 13),
              items: items,
              onChanged: onChanged,
            ),
          ),
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final products = Get.find<ProductsController>();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: C.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: C.cardBorder),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('Article ${widget.number}',
              style: TextStyle(
                  color: C.text, fontSize: 13, fontWeight: FontWeight.w700)),
          const Spacer(),
          if (widget.carton.articles.length > 1)
            GestureDetector(
              onTap: () => ctrl.removeArticle(widget.carton, a),
              child: const Row(children: [
                Icon(Icons.delete_outline_rounded,
                    color: AppColors.red, size: 16),
                SizedBox(width: 4),
                Text('Remove',
                    style: TextStyle(color: AppColors.red, fontSize: 12)),
              ]),
            ),
        ]),
        const SizedBox(height: 10),

        // Row 1: article / name / brand
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
              flex: 2,
              child: _field('Article number *', _no, 'e.g. 92547467',
                  (v) => a.articleNo = v)),
          const SizedBox(width: 10),
          Expanded(
              flex: 3,
              child: _field('Product name', _name, 'e.g. Kids School Shoe',
                  (v) => a.name = v)),
          const SizedBox(width: 10),
          Expanded(
              flex: 2,
              child:
                  _field('Brand', _brand, 'e.g. Clarks', (v) => a.brand = v)),
        ]),
        const SizedBox(height: 10),

        // Row 2: category / gender / prices
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            flex: 3,
            child: Obx(() {
              final cats = products.categories;
              final valid = cats.any((c) => c.id == a.categoryId);
              return _dropdown<String>(
                'Category *',
                valid ? a.categoryId : null,
                [
                  for (final c in cats)
                    DropdownMenuItem(
                        value: c.id, child: Text('${c.emoji} ${c.name}')),
                ],
                (v) {
                  if (v == null) return;
                  setState(() => a.categoryId = v);
                  ctrl.touch();
                },
              );
            }),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: _dropdown<String>(
              'Gender',
              BulkReceiveController.genders.contains(a.gender)
                  ? a.gender
                  : 'Unisex',
              [
                for (final g in BulkReceiveController.genders)
                  DropdownMenuItem(value: g, child: Text(g)),
              ],
              (v) {
                if (v == null) return;
                setState(() => a.gender = v);
              },
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
              flex: 2,
              child: _field('Purchase price *', _cost, '0',
                  (v) => a.cost = double.tryParse(v) ?? 0,
                  numeric: true)),
          const SizedBox(width: 10),
          Expanded(
              flex: 2,
              child: _field('Sale price *', _price, '0',
                  (v) => a.price = double.tryParse(v) ?? 0,
                  numeric: true)),
        ]),
        const SizedBox(height: 14),

        // Sizes
        sLabel('SIZES'),
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          SizedBox(
            width: 170,
            child: TextField(
              controller: _sizes,
              textInputAction: TextInputAction.next,
              onEditingComplete: () {},
              onSubmitted: (v) {
                _applySizes(v);
                // the quantity grid appears / changes → go into it
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) focusNextOnce(context);
                });
              },
              style: TextStyle(color: C.text, fontSize: 13),
              decoration: sDeco(hint: 'e.g. 39-45 or 6,7,8'),
            ),
          ),
          const SizedBox(width: 8),
          sButton('Set sizes', () => _applySizes(_sizes.text)),
          const SizedBox(width: 12),
          Expanded(
            child: Wrap(spacing: 6, runSpacing: 6, children: [
              for (final q in const [
                ['Men 39–45', '39-45'],
                ['Women 36–41', '36-41'],
                ['Kids 25–35', '25-35'],
                ['Small kids 18–28', '18-28'],
              ])
                sChip(q[0], false, () => _applySizes(q[1])),
            ]),
          ),
        ]),
        const SizedBox(height: 12),

        // Colour × size grid
        if (a.sizes.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
                color: C.bg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: C.cardBorder)),
            child: Text(
                'Set the sizes above (for example 39-45) and a quantity grid appears for each colour.',
                style: TextStyle(color: C.textMuted, fontSize: 12)),
          )
        else
          _Grid(ctrl: ctrl, article: a),
        const SizedBox(height: 8),
        Row(children: [
          sButton('Add colour', () => ctrl.addColour(a),
              icon: Icons.palette_rounded, color: AppColors.primary),
          const Spacer(),
          Obx(() {
            ctrl.tick.value;
            final q = a.totalQty;
            return Text('$q pair${q == 1 ? '' : 's'} · ${fmtMoney(q * a.cost)}',
                style: TextStyle(
                    color: C.textSub,
                    fontSize: 12,
                    fontWeight: FontWeight.w700));
          }),
        ]),
      ]),
    );
  }
}

// ── Colour × size quantity grid ──────────────────────────────────────────────

class _Grid extends StatelessWidget {
  final BulkReceiveController ctrl;
  final DraftArticle article;
  const _Grid({required this.ctrl, required this.article});

  static const double _nameW = 150, _cellW = 56, _totalW = 56, _delW = 36;

  Widget _hd(String t, double w) => SizedBox(
        width: w,
        child: Center(
          child: Text(t,
              style: TextStyle(
                  color: C.textSub, fontSize: 12, fontWeight: FontWeight.w700)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final a = article;
    return Container(
      decoration: BoxDecoration(
          color: C.bg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: C.cardBorder)),
      padding: const EdgeInsets.all(10),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            SizedBox(
                width: _nameW,
                child: Text('Colour',
                    style: TextStyle(
                        color: C.textSub,
                        fontSize: 12,
                        fontWeight: FontWeight.w700))),
            for (final s in a.sizes) _hd(s, _cellW),
            _hd('Total', _totalW),
            const SizedBox(width: _delW),
          ]),
          const SizedBox(height: 6),
          for (final col in a.colours)
            Padding(
              key: ValueKey(col.id),
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(children: [
                SizedBox(
                  width: _nameW - 6,
                  child: _ColourName(col: col, ctrl: ctrl),
                ),
                const SizedBox(width: 6),
                for (final s in a.sizes)
                  SizedBox(
                    width: _cellW,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: _QtyCell(
                          key: ValueKey('${col.id}|$s'),
                          col: col,
                          size: s,
                          ctrl: ctrl),
                    ),
                  ),
                SizedBox(
                  width: _totalW,
                  child: Center(
                    child: Obx(() {
                      ctrl.tick.value;
                      final t =
                          a.sizes.fold<int>(0, (s, z) => s + (col.qty[z] ?? 0));
                      return Text('$t',
                          style: TextStyle(
                              color: t > 0 ? C.text : C.textMuted,
                              fontSize: 13,
                              fontWeight: FontWeight.w800));
                    }),
                  ),
                ),
                SizedBox(
                  width: _delW,
                  child: a.colours.length > 1
                      ? IconButton(
                          padding: EdgeInsets.zero,
                          iconSize: 18,
                          tooltip: 'Remove colour',
                          onPressed: () => ctrl.removeColour(a, col),
                          icon: const Icon(Icons.close_rounded,
                              color: AppColors.red),
                        )
                      : const SizedBox.shrink(),
                ),
              ]),
            ),
          // Size totals
          Row(children: [
            SizedBox(
                width: _nameW,
                child: Text('Total per size',
                    style: TextStyle(color: C.textMuted, fontSize: 11))),
            for (final s in a.sizes)
              SizedBox(
                width: _cellW,
                child: Center(
                  child: Obx(() {
                    ctrl.tick.value;
                    final t =
                        a.colours.fold<int>(0, (x, c) => x + (c.qty[s] ?? 0));
                    return Text('$t',
                        style: TextStyle(
                            color: t > 0 ? C.textSub : C.textMuted,
                            fontSize: 11,
                            fontWeight: FontWeight.w600));
                  }),
                ),
              ),
          ]),
        ]),
      ),
    );
  }
}

class _ColourName extends StatefulWidget {
  final DraftColour col;
  final BulkReceiveController ctrl;
  const _ColourName({required this.col, required this.ctrl});

  @override
  State<_ColourName> createState() => _ColourNameState();
}

class _ColourNameState extends State<_ColourName> {
  late final TextEditingController _c =
      TextEditingController(text: widget.col.name);
  final _focus = FocusNode();

  @override
  void dispose() {
    _c.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ColourAutocomplete(
      controller: _c,
      focusNode: _focus,
      onPicked: (v) {
        widget.col.name = v;
        widget.ctrl.touch();
      },
      fieldBuilder: (_, pick) => TextField(
        controller: _c,
        focusNode: _focus,
        textInputAction: TextInputAction.next,
        onEditingComplete: () {},
        onSubmitted: (_) {
          final before = _c.text;
          pick(); // Enter picks the highlighted colour first
          if (_c.text != before) {
            widget.col.name = _c.text;
            widget.ctrl.touch();
            return;
          }
          focusNextOnce(context);
        },
        onChanged: (v) {
          widget.col.name = v;
          widget.ctrl.touch();
        },
        style: TextStyle(color: C.text, fontSize: 13),
        decoration: sDeco(hint: 'e.g. Brown', dense: true),
      ),
    );
  }
}

class _QtyCell extends StatefulWidget {
  final DraftColour col;
  final String size;
  final BulkReceiveController ctrl;
  const _QtyCell(
      {super.key, required this.col, required this.size, required this.ctrl});

  @override
  State<_QtyCell> createState() => _QtyCellState();
}

class _QtyCellState extends State<_QtyCell> {
  late final TextEditingController _c;
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    final q = widget.col.qty[widget.size] ?? 0;
    _c = TextEditingController(text: q > 0 ? '$q' : '');
    // Entering a cell selects its number so typing replaces it.
    _focus.addListener(() {
      if (_focus.hasFocus) {
        _c.selection =
            TextSelection(baseOffset: 0, extentOffset: _c.text.length);
      }
    });
  }

  @override
  void dispose() {
    _c.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _c,
      focusNode: _focus,
      textAlign: TextAlign.center,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.next,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(5),
      ],
      onEditingComplete: () {},
      onSubmitted: (_) => focusNextOnce(context),
      onChanged: (v) {
        widget.col.qty[widget.size] = int.tryParse(v) ?? 0;
        widget.ctrl.touch();
      },
      style:
          TextStyle(color: C.text, fontSize: 13, fontWeight: FontWeight.w700),
      decoration: sDeco(hint: '0', dense: true),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Summary + Save
// ─────────────────────────────────────────────────────────────────────────────

class _SummaryPanel extends StatelessWidget {
  final BulkReceiveController ctrl;
  const _SummaryPanel({required this.ctrl});

  Widget _row(String label, String value, {Color? color, bool big = false}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          Expanded(
              child: Text(label,
                  style: TextStyle(color: C.textSub, fontSize: 13))),
          Text(value,
              style: TextStyle(
                  color: color ?? C.text,
                  fontSize: big ? 17 : 14,
                  fontWeight: FontWeight.w800)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    return sCard(
      child: Obx(() {
        ctrl.tick.value;
        ctrl.cartons.length;
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Summary',
              style: TextStyle(
                  color: C.text, fontSize: 15, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          _row('Total cartons', '${ctrl.totalCartons}'),
          _row('Total articles', '${ctrl.totalArticles}'),
          _row('Total variants', '${ctrl.totalVariants}'),
          _row('Total pairs', '${ctrl.totalPairs}'),
          _row('Barcode labels', '${ctrl.totalLabels}'),
          Divider(color: C.cardBorder, height: 20),
          _row('Purchase amount', fmtMoney(ctrl.totalAmount),
              color: AppColors.primary, big: true),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: GestureDetector(
              onTap: ctrl.saving.value ? null : ctrl.reviewAndSave,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 13),
                decoration: BoxDecoration(
                    color: ctrl.saving.value ? C.cardBorder : AppColors.primary,
                    borderRadius: BorderRadius.circular(10)),
                child:
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Icon(Icons.check_circle_rounded,
                      color: Colors.white, size: 17),
                  const SizedBox(width: 8),
                  Text(ctrl.saving.value ? 'Saving…' : 'Review & Save',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w800)),
                ]),
              ),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: Center(
              child: TextButton(
                onPressed: () async {
                  final ok = await Get.dialog<bool>(AlertDialog(
                    backgroundColor: C.card,
                    title: Text('Clear everything?',
                        style: TextStyle(color: C.text)),
                    content: Text(
                        'This removes all cartons and quantities you typed. '
                        'Nothing has been saved yet.',
                        style: TextStyle(color: C.textSub)),
                    actions: [
                      TextButton(
                          onPressed: () => Get.back(result: false),
                          child: const Text('Keep')),
                      TextButton(
                          onPressed: () => Get.back(result: true),
                          child: const Text('Clear',
                              style: TextStyle(color: AppColors.red))),
                    ],
                  ));
                  if (ok == true) ctrl.resetAll();
                },
                child: Text('Clear all',
                    style: TextStyle(color: C.textSub, fontSize: 12)),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
              'Saving creates new products, adds stock to ones that exist, '
              'records the stock movement and opens label printing '
              '(one label per pair).',
              style: TextStyle(color: C.textMuted, fontSize: 11, height: 1.4)),
        ]);
      }),
    );
  }
}

/// Narrow windows: totals in a bar under the form.
class _SummaryBar extends StatelessWidget {
  final BulkReceiveController ctrl;
  const _SummaryBar({required this.ctrl});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: C.card,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Obx(() {
        ctrl.tick.value;
        return Row(children: [
          Expanded(
            child: Wrap(spacing: 16, runSpacing: 4, children: [
              Text('${ctrl.totalCartons} cartons',
                  style: TextStyle(color: C.textSub, fontSize: 12)),
              Text('${ctrl.totalArticles} articles',
                  style: TextStyle(color: C.textSub, fontSize: 12)),
              Text('${ctrl.totalVariants} variants',
                  style: TextStyle(color: C.textSub, fontSize: 12)),
              Text('${ctrl.totalPairs} pairs',
                  style: TextStyle(
                      color: C.text,
                      fontSize: 12,
                      fontWeight: FontWeight.w700)),
              Text(fmtMoney(ctrl.totalAmount),
                  style: const TextStyle(
                      color: AppColors.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w800)),
            ]),
          ),
          sButton('Review & Save', ctrl.reviewAndSave,
              icon: Icons.check_circle_rounded,
              primary: true,
              busy: ctrl.saving.value),
        ]);
      }),
    );
  }
}
