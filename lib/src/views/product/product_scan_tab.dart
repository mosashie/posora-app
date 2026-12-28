// lib/src/views/product/product_scan_tab.dart
//
// Products → Scan
//   An empty screen. Scan any sticker (or type an article number / barcode /
//   name and press Enter) and the whole article appears: every colour and
//   size with how many are left, plus the single items to edit or print.
//
// ProductsScreen registers the scanner for the whole Products page, so a
// scan on the Products or Categories tab jumps here by itself.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:posora/db/barcode_dao.dart';
import 'package:posora/db/database_helper.dart';
import 'package:posora/db/database_services.dart';
import 'package:posora/src/controllers/auth/auth_controller.dart';
import 'package:posora/src/controllers/bulk_receive_controller.dart';
import 'package:posora/src/controllers/product_controller.dart';
import 'package:posora/src/models/app_models.dart';
import 'package:posora/src/models/receiving_models.dart';
import 'package:posora/src/models/user_model.dart';
import 'package:posora/src/theme/ai_app_theme.dart';
import 'package:posora/src/views/product/print_labels_dialog.dart';
import 'package:posora/src/views/product/product_from_sheet.dart';
import 'package:posora/src/views/stock/bulk_receive_screen.dart';

/// Tab numbers in [ProductsController.selectedTab]:
/// 0 = Scan (first, empty), 1 = Products, 2 = Categories, 3 = Settings.
const int kProductScanTab = 0;
const int kProductListTab = 1;
const int kProductCategoriesTab = 2;
const int kProductSettingsTab = 3;

// ═════════════════════════════════════════════════════════════════════════════
//  Lookup state (one per app)
// ═════════════════════════════════════════════════════════════════════════════

class ScanResult {
  final String query;

  /// The product whose barcode was scanned (null when an article was typed).
  final ProductModel? scanned;

  /// Every colour / size of the article (or the one plain product).
  final List<ProductModel> variants;

  /// Several different products matched a typed word — pick one.
  final List<ProductModel> matches;

  const ScanResult({
    required this.query,
    this.scanned,
    this.variants = const [],
    this.matches = const [],
  });

  bool get notFound => variants.isEmpty && matches.isEmpty;
}

class ScanLookup {
  ScanLookup._();
  static final ScanLookup instance = ScanLookup._();

  final result = Rxn<ScanResult>();
  final busy = false.obs;
  final input = TextEditingController();
  final scanFocus = FocusNode();

  StreamSubscription<String>? _sub;
  Timer? _debounce;

  int _users = 0;

  /// Keep the card up to date while stock changes (sales, receiving, edits).
  /// Counted, because Flutter builds a new Products page before it disposes
  /// the old one.
  void start() {
    _users++;
    _sub ??= DatabaseHelper.instance.onChange.listen((t) {
      if (t != 'products') return;
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 300), refresh);
    });
  }

  void stop() {
    if (_users > 0) _users--;
    if (_users > 0) return;
    _sub?.cancel();
    _sub = null;
    _debounce?.cancel();
  }

  /// A barcode arrived from the scanner.
  void onScan(String code) {
    input.clear();
    if (Get.isRegistered<ProductsController>()) {
      Get.find<ProductsController>().selectedTab.value = kProductScanTab;
    }
    lookup(code);
  }

  void clear() {
    result.value = null;
    input.clear();
  }

  static void _sort(List<ProductModel> l) => l.sort((a, b) {
        final c = a.color.toLowerCase().compareTo(b.color.toLowerCase());
        return c != 0 ? c : compareSizes(a.size, b.size);
      });

  Future<ScanResult> _forProduct(String q, ProductModel p) async {
    var v = await BarcodeDao.instance.siblingsOf(p);
    v = v.where((x) => x.isActive || x.id == p.id).toList();
    if (v.isEmpty) v = [p];
    _sort(v);
    return ScanResult(query: q, scanned: p, variants: v);
  }

  /// Show the article of [p] (picked from a list of matches).
  Future<void> open(ProductModel p) async {
    result.value = await _forProduct(p.barcode, p);
  }

  Future<void> lookup(String raw, {bool quiet = false}) async {
    final q = raw.trim();
    if (q.isEmpty) return;
    if (!quiet) busy.value = true;
    try {
      final db = await DatabaseHelper.instance.database;

      // 1. a barcode (new or old), SKU or old alias
      final found = await DatabaseService.instance.findProductForScan(q);
      if (found != null) {
        result.value = await _forProduct(q, found);
        return;
      }

      // 2. the 8-digit article code, or an article typed as text
      var variants = await BarcodeDao.instance.variantsByCode(q);
      if (variants.isEmpty) {
        final rows = await db.rawQuery(
            'SELECT * FROM products WHERE LOWER(TRIM(article)) = ?',
            [q.toLowerCase()]);
        variants = rows.map(ProductModel.fromMap).toList();
      }
      variants = variants.where((p) => p.isActive).toList();
      if (variants.isNotEmpty) {
        _sort(variants);
        result.value = ScanResult(query: q, variants: variants);
        return;
      }

      // 3. part of a name / article / colour / barcode
      final like = '%${q.toLowerCase()}%';
      final rows = await db.rawQuery(
          'SELECT * FROM products WHERE is_active = 1 AND ('
          'LOWER(name) LIKE ? OR LOWER(article) LIKE ? OR '
          'LOWER(barcode) LIKE ? OR LOWER(color) LIKE ?) '
          'ORDER BY name LIMIT 80',
          [like, like, like, like]);
      final matches = rows.map(ProductModel.fromMap).toList();
      if (matches.length == 1) {
        result.value = await _forProduct(q, matches.first);
        return;
      }
      result.value = ScanResult(query: q, matches: matches);
    } catch (_) {
      result.value = ScanResult(query: q);
    } finally {
      busy.value = false;
    }
  }

  Future<void> refresh() async {
    final r = result.value;
    if (r == null) return;
    try {
      if (r.scanned != null) {
        final db = await DatabaseHelper.instance.database;
        final rows = await db.query('products',
            where: 'id = ?', whereArgs: [r.scanned!.id], limit: 1);
        if (rows.isNotEmpty) {
          result.value =
              await _forProduct(r.query, ProductModel.fromMap(rows.first));
          return;
        }
      }
      if (r.matches.isEmpty) await lookup(r.query, quiet: true);
    } catch (_) {}
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  The tab
// ═════════════════════════════════════════════════════════════════════════════

class ProductScanTab extends StatelessWidget {
  const ProductScanTab({super.key});

  ScanLookup get _l => ScanLookup.instance;

  void _submit() {
    final t = _l.input.text;
    _l.input.clear();
    _l.lookup(t);
    _l.scanFocus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 14, 24, 10),
        child: Row(children: [
          Expanded(
            child: TextField(
              controller: _l.input,
              focusNode: _l.scanFocus,
              autofocus: true,
              textInputAction: TextInputAction.done,
              onEditingComplete: () {},
              onSubmitted: (_) => _submit(),
              style: TextStyle(color: C.text, fontSize: 14),
              decoration: InputDecoration(
                hintText:
                    'Scan a barcode — or type an article / barcode / name and press Enter',
                hintStyle: TextStyle(color: C.textMuted, fontSize: 13),
                prefixIcon: const Icon(Icons.qr_code_scanner_rounded,
                    color: AppColors.green, size: 20),
                filled: true,
                fillColor: C.card,
                contentPadding: const EdgeInsets.symmetric(vertical: 13),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: C.cardBorder)),
                enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: C.cardBorder)),
                focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide:
                        const BorderSide(color: AppColors.green, width: 1.8)),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Obx(() => _l.result.value == null
              ? const SizedBox.shrink()
              : OutlinedButton.icon(
                  onPressed: () {
                    _l.clear();
                    _l.scanFocus.requestFocus();
                  },
                  icon: const Icon(Icons.clear_rounded, size: 16),
                  label: const Text('Clear'),
                )),
        ]),
      ),
      Expanded(
        child: Obx(() {
          final r = _l.result.value;
          final busy = _l.busy.value;
          if (r == null) {
            return busy
                ? const Center(
                    child:
                        CircularProgressIndicator(color: AppColors.primary))
                : const _EmptyScan();
          }
          if (r.matches.isNotEmpty) return _MatchList(r);
          if (r.notFound) return _NotFound(r.query);
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 40),
            child: _ArticleView(r),
          );
        }),
      ),
    ]);
  }
}

class _EmptyScan extends StatelessWidget {
  const _EmptyScan();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 96,
          height: 96,
          decoration: BoxDecoration(
            color: AppColors.green.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.qr_code_scanner_rounded,
              size: 46, color: AppColors.green),
        ),
        const SizedBox(height: 18),
        Text('Scan a barcode',
            style: TextStyle(
                color: C.text, fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        SizedBox(
          width: 420,
          child: Text(
              'Scan any sticker and the whole article shows here — every '
              'colour, every size, and how many are left.',
              textAlign: TextAlign.center,
              style: TextStyle(color: C.textSub, fontSize: 13, height: 1.4)),
        ),
      ]),
    );
  }
}

class _NotFound extends StatelessWidget {
  final String query;
  const _NotFound(this.query);

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.search_off_rounded, size: 46, color: AppColors.red),
        const SizedBox(height: 12),
        Text('Nothing found for "$query"',
            style: TextStyle(
                color: C.text, fontSize: 16, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text('Check the sticker, or add the product first.',
            style: TextStyle(color: C.textSub, fontSize: 12.5)),
      ]),
    );
  }
}

class _MatchList extends StatelessWidget {
  final ScanResult r;
  const _MatchList(this.r);

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 30),
      itemCount: r.matches.length + 1,
      separatorBuilder: (_, __) => Divider(color: C.cardBorder, height: 1),
      itemBuilder: (_, i) {
        if (i == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text('${r.matches.length} items match "${r.query}" — tap one',
                style: TextStyle(color: C.textSub, fontSize: 12.5)),
          );
        }
        final p = r.matches[i - 1];
        return InkWell(
          onTap: () => ScanLookup.instance.open(p),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
            child: Row(children: [
              Text(p.emoji, style: const TextStyle(fontSize: 20)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.name,
                          style: TextStyle(
                              color: C.text,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700)),
                      if (p.hasVariantInfo)
                        Text(
                            [
                              if (p.article.isNotEmpty) 'Article ${p.article}',
                              if (p.color.isNotEmpty) p.color,
                              if (p.size.isNotEmpty) 'size ${p.size}',
                            ].join('  ·  '),
                            style: TextStyle(color: C.textSub, fontSize: 11.5)),
                    ]),
              ),
              Text('${p.stockLabel} in stock',
                  style: TextStyle(color: C.textSub, fontSize: 12)),
              const SizedBox(width: 6),
              Icon(Icons.chevron_right_rounded, color: C.textMuted),
            ]),
          ),
        );
      },
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  One article (or one plain product)
// ═════════════════════════════════════════════════════════════════════════════

class _ArticleView extends StatelessWidget {
  final ScanResult r;
  const _ArticleView(this.r);

  List<ProductModel> get v => r.variants;
  ProductModel get first => r.scanned ?? v.first;

  bool get _isArticle =>
      v.length > 1 ||
      v.any((p) => p.size.trim().isNotEmpty || p.color.trim().isNotEmpty);

  bool get _canEdit => AuthController.to.can(Perm.productsEdit);

  static String _baseName(ProductModel p) {
    var n = p.name;
    for (final t in [p.size.trim(), p.color.trim()]) {
      if (t.isNotEmpty && n.endsWith(' - $t')) {
        n = n.substring(0, n.length - t.length - 3);
      }
    }
    return n;
  }

  String _categoryName() {
    if (!Get.isRegistered<ProductsController>()) return '';
    for (final c in Get.find<ProductsController>().categories) {
      if (c.id == first.categoryId) return c.name;
    }
    return '';
  }

  void _edit(BuildContext context, ProductModel p) {
    if (!_canEdit) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ProductFormSheet(product: p),
    );
  }

  Future<void> _print(ProductModel p) async {
    final q = await Get.find<ProductsController>().ensureBarcode(p);
    showPrintLabelsDialog(
      name: q.name,
      price: q.price,
      unit: q.unit,
      barcode: q.barcode,
      article: q.article,
      color: q.color,
      size: q.size,
      initialCopies: q.stock.floor() < 1 ? 1 : q.stock.floor(),
    );
  }

  /// Opens Receive Stock with this article's old details already filled in
  /// (article no., brand, name, category, prices, sizes, colours) — only the
  /// new quantities are left to type.
  void _receive() {
    if (first.article.trim().isNotEmpty) {
      final c = Get.isRegistered<BulkReceiveController>()
          ? Get.find<BulkReceiveController>()
          : Get.put(BulkReceiveController(), permanent: true);
      c.prefillFromArticle(v);
    }
    Get.to(() => const BulkReceiveScreen());
  }

  static Color _stockColor(ProductModel p) => p.stock <= 0
      ? AppColors.red
      : (p.stock <= p.lowStockAlert ? AppColors.orange : AppColors.green);

  Widget _card({required Widget child, EdgeInsets? padding}) => Container(
        width: double.infinity,
        padding: padding ?? const EdgeInsets.all(18),
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: C.cardBorder),
        ),
        child: child,
      );

  Widget _btn(String label, IconData icon, Color color, VoidCallback onTap,
          {bool filled = false}) =>
      GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
          decoration: BoxDecoration(
            color: filled ? color : color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: color.withOpacity(filled ? 1 : 0.4)),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 15, color: filled ? Colors.white : color),
            const SizedBox(width: 6),
            Text(label,
                style: TextStyle(
                    color: filled ? Colors.white : color,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700)),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final total = v.fold<double>(0, (s, p) => s + p.stock);
    final prices = v.map((p) => p.price).toSet().toList()..sort();
    final priceText = prices.length == 1
        ? 'Rs ${prices.first.toStringAsFixed(0)}'
        : 'Rs ${prices.first.toStringAsFixed(0)} – ${prices.last.toStringAsFixed(0)}';
    final colours = <String>{
      for (final p in v)
        if (p.color.trim().isNotEmpty) p.color.trim().toLowerCase()
    };
    final sizes = <String>{
      for (final p in v)
        if (p.size.trim().isNotEmpty) p.size.trim()
    };
    final cat = _categoryName();
    final totalColor = total <= 0
        ? AppColors.red
        : (v.any((p) => p.stock <= 0 || p.stock <= p.lowStockAlert)
            ? AppColors.orange
            : AppColors.green);

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // ── Header ──────────────────────────────────────────────────────────
      _card(
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 56,
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.1),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(first.emoji, style: const TextStyle(fontSize: 28)),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_isArticle ? _baseName(first) : first.name,
                      style: TextStyle(
                          color: C.text,
                          fontSize: 20,
                          fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Wrap(spacing: 8, runSpacing: 6, children: [
                    if (first.article.isNotEmpty)
                      _pill('Article ${first.article}', AppColors.primary),
                    if (first.articleCode.isNotEmpty)
                      _pill('Code ${first.articleCode}', AppColors.purple),
                    if (cat.isNotEmpty) _pill(cat, AppColors.green),
                    _pill(priceText, AppColors.orange),
                    if (_isArticle)
                      _pill(
                          '${colours.length} colour${colours.length == 1 ? '' : 's'}'
                          ' · ${sizes.length} size${sizes.length == 1 ? '' : 's'}',
                          C.textSub),
                  ]),
                  if (r.scanned != null && _isArticle) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.green.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(
                            color: AppColors.green.withOpacity(0.35)),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.qr_code_scanner_rounded,
                            size: 15, color: AppColors.green),
                        const SizedBox(width: 8),
                        Text(
                            'Scanned:  ${r.scanned!.color.isEmpty ? '' : '${r.scanned!.color}  ·  '}'
                            '${r.scanned!.size.isEmpty ? '' : 'size ${r.scanned!.size}  ·  '}'
                            '${r.scanned!.stockLabel} in stock',
                            style: TextStyle(
                                color: C.text,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700)),
                      ]),
                    ),
                  ],
                ]),
          ),
          const SizedBox(width: 16),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(fmtQty(total),
                style: TextStyle(
                    color: totalColor,
                    fontSize: 38,
                    fontWeight: FontWeight.w900,
                    height: 1)),
            const SizedBox(height: 2),
            Text(_isArticle ? 'in stock (all)' : 'in stock',
                style: TextStyle(color: C.textSub, fontSize: 12)),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              if (_canEdit && r.scanned != null)
                _btn('Edit', Icons.edit_rounded, AppColors.primary,
                    () => _edit(context, r.scanned!),
                    filled: true),
              if (r.scanned != null)
                _btn('Print label', Icons.qr_code_2_rounded, AppColors.purple,
                    () => _print(r.scanned!)),
              if (AuthController.to.can(Perm.stockReceive))
                _btn(
                    first.article.isNotEmpty ? 'Receive more' : 'Receive stock',
                    Icons.inventory_2_rounded,
                    AppColors.green,
                    _receive),
            ]),
          ]),
        ]),
      ),

      // ── Colour × size stock grid ────────────────────────────────────────
      if (_isArticle && (colours.isNotEmpty || sizes.isNotEmpty))
        _card(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
          child: _StockGrid(
            variants: v,
            scannedId: r.scanned?.id,
            onTapCell: (p) => _edit(context, p),
            canEdit: _canEdit,
          ),
        ),

      // ── Every item ──────────────────────────────────────────────────────
      _card(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_isArticle ? 'All items of this article' : 'Item',
              style: TextStyle(
                  color: C.text, fontSize: 14, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          for (final p in v)
            Container(
              decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: C.cardBorder))),
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(children: [
                if (_isArticle) ...[
                  SizedBox(
                      width: 120,
                      child: Text(p.color.isEmpty ? '—' : p.color,
                          style: TextStyle(
                              color: C.text,
                              fontSize: 13,
                              fontWeight: FontWeight.w700))),
                  SizedBox(
                      width: 60,
                      child: Text(p.size.isEmpty ? '—' : p.size,
                          style: TextStyle(color: C.text, fontSize: 13))),
                ] else
                  Expanded(
                      flex: 2,
                      child: Text(p.name,
                          style: TextStyle(
                              color: C.text,
                              fontSize: 13,
                              fontWeight: FontWeight.w700))),
                Expanded(
                    flex: 3,
                    child: SelectableText(
                        p.barcode.isEmpty ? '(no barcode)' : p.barcode,
                        style: TextStyle(
                            color: C.textSub,
                            fontSize: 11.5,
                            fontFamily: 'monospace'))),
                SizedBox(
                    width: 80,
                    child: Text('Rs ${p.price.toStringAsFixed(0)}',
                        style: TextStyle(color: C.textSub, fontSize: 12))),
                Container(
                  width: 62,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  decoration: BoxDecoration(
                    color: _stockColor(p).withOpacity(0.12),
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Text(p.stockLabel,
                      style: TextStyle(
                          color: _stockColor(p),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800)),
                ),
                const SizedBox(width: 8),
                if (_canEdit)
                  IconButton(
                    tooltip: 'Edit',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _edit(context, p),
                    icon: const Icon(Icons.edit_rounded,
                        size: 17, color: AppColors.primary),
                  ),
                IconButton(
                  tooltip: 'Print label',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _print(p),
                  icon: const Icon(Icons.qr_code_2_rounded,
                      size: 18, color: AppColors.purple),
                ),
              ]),
            ),
        ]),
      ),
    ]);
  }

  Widget _pill(String t, Color c) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: c.withOpacity(0.12),
          borderRadius: BorderRadius.circular(7),
        ),
        child: Text(t,
            style: TextStyle(
                color: c, fontSize: 11.5, fontWeight: FontWeight.w700)),
      );
}

// ═════════════════════════════════════════════════════════════════════════════
//  Colour × size grid
// ═════════════════════════════════════════════════════════════════════════════

class _StockGrid extends StatelessWidget {
  final List<ProductModel> variants;
  final String? scannedId;
  final void Function(ProductModel) onTapCell;
  final bool canEdit;

  const _StockGrid({
    required this.variants,
    required this.scannedId,
    required this.onTapCell,
    required this.canEdit,
  });

  static const double _nameW = 130;
  static const double _cellW = 56;
  static const double _totW = 70;

  @override
  Widget build(BuildContext context) {
    // colour key → display name; size list
    final colourNames = <String, String>{};
    for (final p in variants) {
      final k = p.color.trim().toLowerCase();
      colourNames.putIfAbsent(k, () => p.color.trim());
    }
    final colourKeys = colourNames.keys.toList()..sort();
    final sizes = <String>{for (final p in variants) p.size.trim()}.toList()
      ..sort(compareSizes);

    // (colour|size) → items
    final cell = <String, List<ProductModel>>{};
    for (final p in variants) {
      final k = '${p.color.trim().toLowerCase()}|${p.size.trim()}';
      (cell[k] ??= []).add(p);
    }

    double colTotal(String size) => variants
        .where((p) => p.size.trim() == size)
        .fold<double>(0, (s, p) => s + p.stock);
    double rowTotal(String ck) => variants
        .where((p) => p.color.trim().toLowerCase() == ck)
        .fold<double>(0, (s, p) => s + p.stock);
    final grand = variants.fold<double>(0, (s, p) => s + p.stock);

    Widget head(String t, double w, {bool left = false}) => SizedBox(
        width: w,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(t,
              textAlign: left ? TextAlign.left : TextAlign.center,
              style: TextStyle(
                  color: C.textSub,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800)),
        ));

    Widget qtyCell(ProductModel? p) {
      if (p == null) {
        return SizedBox(
            width: _cellW,
            height: 38,
            child: Center(
                child: Text('–',
                    style: TextStyle(color: C.textMuted, fontSize: 13))));
      }
      final all = cell['${p.color.trim().toLowerCase()}|${p.size.trim()}']!;
      final qty = all.fold<double>(0, (s, x) => s + x.stock);
      final col = qty <= 0
          ? AppColors.red
          : (qty <= p.lowStockAlert ? AppColors.orange : AppColors.green);
      final isScanned = all.any((x) => x.id == scannedId);
      return Tooltip(
        message: '${p.barcode.isEmpty ? 'no barcode' : p.barcode}'
            '${canEdit ? '\nTap to edit' : ''}',
        child: GestureDetector(
          onTap: canEdit ? () => onTapCell(p) : null,
          child: Container(
            width: _cellW - 6,
            height: 34,
            margin: const EdgeInsets.fromLTRB(3, 2, 3, 2),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: col.withOpacity(0.13),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                  color: isScanned ? AppColors.primary : Colors.transparent,
                  width: isScanned ? 2.2 : 1),
            ),
            child: Text(fmtQty(qty),
                style: TextStyle(
                    color: col, fontSize: 13.5, fontWeight: FontWeight.w800)),
          ),
        ),
      );
    }

    final rows = <Widget>[
      // header
      Row(children: [
        head('Colour  \\  Size', _nameW, left: true),
        for (final s in sizes) head(s.isEmpty ? '—' : s, _cellW),
        head('Total', _totW),
      ]),
      for (final ck in colourKeys)
        Container(
          decoration: BoxDecoration(
              border: Border(top: BorderSide(color: C.cardBorder))),
          child: Row(children: [
            SizedBox(
                width: _nameW,
                child: Text(
                    colourNames[ck]!.isEmpty ? '—' : colourNames[ck]!,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: C.text,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800))),
            for (final s in sizes)
              qtyCell((cell['$ck|$s'] ?? const []).isEmpty
                  ? null
                  : cell['$ck|$s']!.first),
            SizedBox(
                width: _totW,
                child: Text(fmtQty(rowTotal(ck)),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: C.text,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800))),
          ]),
        ),
      // footer
      Container(
        margin: const EdgeInsets.only(top: 4),
        padding: const EdgeInsets.only(top: 6),
        decoration: BoxDecoration(
            border: Border(top: BorderSide(color: C.textMuted, width: 1.2))),
        child: Row(children: [
          SizedBox(
              width: _nameW,
              child: Text('Total',
                  style: TextStyle(
                      color: C.textSub,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800))),
          for (final s in sizes)
            SizedBox(
                width: _cellW,
                child: Text(fmtQty(colTotal(s)),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: C.textSub,
                        fontSize: 13,
                        fontWeight: FontWeight.w800))),
          SizedBox(
              width: _totW,
              child: Text(fmtQty(grand),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: AppColors.primary,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w900))),
        ]),
      ),
    ];

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Text('Stock by colour and size',
            style: TextStyle(
                color: C.text, fontSize: 14, fontWeight: FontWeight.w800)),
        const Spacer(),
        _legend(AppColors.green, 'OK'),
        const SizedBox(width: 12),
        _legend(AppColors.orange, 'Low'),
        const SizedBox(width: 12),
        _legend(AppColors.red, 'Out'),
      ]),
      const SizedBox(height: 12),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: rows),
      ),
    ]);
  }

  Widget _legend(Color c, String t) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
                color: c.withOpacity(0.6),
                borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 5),
        Text(t, style: TextStyle(color: C.textSub, fontSize: 11)),
      ]);
}
