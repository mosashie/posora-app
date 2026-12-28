// lib/src/views/product/barcodes_screen.dart
//
// "Barcodes": every article with its colours and sizes, the new barcode
// format (12341234-GY-31), converting old barcodes (the old ones keep
// working), and the colour codes.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:posora/db/barcode_dao.dart';
import 'package:posora/db/database_helper.dart';
import 'package:posora/src/controllers/product_controller.dart';
import 'package:posora/src/models/app_models.dart';
import 'package:posora/src/services/colour_code_service.dart';
import 'package:posora/src/theme/ai_app_theme.dart';
import 'package:posora/src/utils/article_barcode.dart';

class BarcodesScreen extends StatefulWidget {
  /// true = shown inside the Products → Settings tab (no app bar of its own).
  final bool embedded;
  const BarcodesScreen({super.key, this.embedded = false});

  @override
  State<BarcodesScreen> createState() => _BarcodesScreenState();
}

class _BarcodesScreenState extends State<BarcodesScreen> {
  final _dao = BarcodeDao.instance;
  final _search = TextEditingController();
  StreamSubscription<String>? _sub;
  Timer? _debounce;

  List<ArticleSummary> _all = [];
  int _noArticle = 0;
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
    _sub = DatabaseHelper.instance.onChange.listen((t) {
      if (t != 'products') return;
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 300), _load);
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final list = await _dao.articleSummaries();
      final n = await _dao.productsWithoutArticle();
      if (!mounted) return;
      setState(() {
        _all = list;
        _noArticle = n;
        _loading = false;
      });
    } catch (e) {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<ArticleSummary> get _shown {
    final q = _search.text.trim().toLowerCase();
    if (q.isEmpty) return _all;
    final code = ArticleBarcode.articleCodeOf(q);
    return _all
        .where((a) =>
            a.article.toLowerCase().contains(q) ||
            (code != null && a.articleCode == code) ||
            (a.articleCode.isNotEmpty && a.articleCode.contains(q)))
        .toList();
  }

  int get _oldTotal => _all.fold(0, (s, a) => s + a.oldFormat);

  void _toast(String t, String m, {bool ok = true}) => Get.snackbar(t, m,
      backgroundColor: ok ? const Color(0xFF0D2E1F) : const Color(0xFF2A1A1A),
      colorText: ok ? AppColors.green : AppColors.red,
      duration: const Duration(seconds: 3));

  Future<void> _convert({List<String>? articles, required String what}) async {
    final yes = await Get.dialog<bool>(AlertDialog(
      backgroundColor: C.card,
      title: Text('Convert $what?',
          style: TextStyle(color: C.text, fontSize: 16)),
      content: SizedBox(
        width: 380,
        child: Text(
            'Each size and colour gets a new barcode like 12341234-GY-31.\n\n'
            'The old barcodes are kept and still scan, so old stickers on the '
            'shelf keep working. Nothing is deleted.\n\n'
            'Print new labels when you want them on the shoes.',
            style: TextStyle(color: C.textSub, fontSize: 13)),
      ),
      actions: [
        TextButton(
            onPressed: () => Get.back(result: false),
            child: const Text('Cancel')),
        ElevatedButton(
            onPressed: () => Get.back(result: true),
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white),
            child: const Text('Convert')),
      ],
    ));
    if (yes != true) return;
    setState(() => _busy = true);
    try {
      final r = await _dao.convert(
          articles: articles,
          customColours: ColourCodeService.instance.snapshot);
      if (Get.isRegistered<ProductsController>()) {
        await Get.find<ProductsController>().loadAll();
      }
      _toast('✅ Done',
          '${r.products} products in ${r.articles} articles now have the new barcode '
          '(${r.aliases} old barcodes kept).');
    } catch (e) {
      _toast('Failed', '$e', ok: false);
    } finally {
      if (mounted) setState(() => _busy = false);
      _load();
    }
  }

  Future<void> _showArticle(ArticleSummary a) async {
    final list = a.articleCode.isNotEmpty
        ? await _dao.variantsByCode(a.articleCode)
        : (await _dao.siblingsOf(ProductModel(
            id: '',
            name: '',
            categoryId: '',
            price: 0,
            stock: 0,
            emoji: '',
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
            article: a.article)));
    final aliases = <String, List<String>>{};
    for (final p in list) {
      aliases[p.id] = await _dao.aliasesOf(p.id);
    }
    await Get.dialog(Dialog(
      backgroundColor: C.card,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640, maxHeight: 560),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                  child: Text('Article ${a.article}',
                      style: TextStyle(
                          color: C.text,
                          fontSize: 17,
                          fontWeight: FontWeight.w800))),
              IconButton(
                  onPressed: () => Get.back(), icon: const Icon(Icons.close)),
            ]),
            Text(
                a.articleCode.isEmpty
                    ? 'No article code yet — press Convert.'
                    : 'Article code ${a.articleCode}   ·   ${list.length} colours / sizes   ·   '
                        '${list.fold<double>(0, (s, p) => s + p.stock).toStringAsFixed(0)} in stock',
                style: TextStyle(color: C.textSub, fontSize: 12)),
            const SizedBox(height: 10),
            Expanded(
              child: ListView.separated(
                itemCount: list.length,
                separatorBuilder: (_, __) =>
                    Divider(color: C.cardBorder, height: 1),
                itemBuilder: (_, i) {
                  final p = list[i];
                  final al = aliases[p.id] ?? const [];
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Row(children: [
                      SizedBox(
                          width: 110,
                          child: Text(p.color.isEmpty ? '—' : p.color,
                              style: TextStyle(
                                  color: C.text,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700))),
                      SizedBox(
                          width: 50,
                          child: Text(p.size,
                              style: TextStyle(color: C.text, fontSize: 13))),
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            SelectableText(
                                p.barcode.isEmpty ? '(no barcode)' : p.barcode,
                                style: TextStyle(
                                    color: ArticleBarcode.isNewFormat(p.barcode)
                                        ? AppColors.green
                                        : AppColors.orange,
                                    fontSize: 12,
                                    fontFamily: 'monospace')),
                            if (al.isNotEmpty)
                              Text('also scans: ${al.join(', ')}',
                                  style: TextStyle(
                                      color: C.textMuted, fontSize: 10.5)),
                          ])),
                      Text('${p.stockLabel} pcs',
                          style: TextStyle(color: C.textSub, fontSize: 12)),
                    ]),
                  );
                },
              ),
            ),
          ]),
        ),
      ),
    ));
  }

  Future<void> _colourCodes() async {
    final db = await DatabaseHelper.instance.database;
    final rows = await db.rawQuery(
        "SELECT DISTINCT TRIM(color) AS c FROM products WHERE TRIM(color) <> '' ORDER BY LOWER(TRIM(color))");
    final names = rows.map((r) => r['c'] as String).toList();
    final svc = ColourCodeService.instance;
    final ctrls = {
      for (final n in names) n: TextEditingController(text: svc.codeFor(n))
    };
    await Get.dialog(AlertDialog(
      backgroundColor: C.card,
      title: Text('Colour codes',
          style: TextStyle(color: C.text, fontSize: 16)),
      content: SizedBox(
        width: 380,
        height: 420,
        child: names.isEmpty
            ? Text('No colours yet. Colours appear here after you add shoes.',
                style: TextStyle(color: C.textSub))
            : Column(children: [
                Text(
                    'The 2 letters used in the barcode, e.g. Grey → GY. '
                    'A change only affects NEW barcodes.',
                    style: TextStyle(color: C.textSub, fontSize: 12)),
                const SizedBox(height: 8),
                Expanded(
                  child: ListView(children: [
                    for (final n in names)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(children: [
                          Expanded(
                              child: Text(n,
                                  style:
                                      TextStyle(color: C.text, fontSize: 13))),
                          SizedBox(
                            width: 70,
                            child: TextField(
                              controller: ctrls[n],
                              maxLength: 3,
                              textCapitalization: TextCapitalization.characters,
                              style: TextStyle(color: C.text, fontSize: 13),
                              decoration: const InputDecoration(
                                  counterText: '', isDense: true),
                            ),
                          ),
                        ]),
                      ),
                  ]),
                ),
              ]),
      ),
      actions: [
        TextButton(onPressed: () => Get.back(), child: const Text('Cancel')),
        ElevatedButton(
            onPressed: () async {
              for (final n in names) {
                final v = ctrls[n]!.text.trim().toUpperCase();
                final cur = svc.codeFor(n);
                if (v.isNotEmpty && v != cur) await svc.setCode(n, v);
              }
              Get.back();
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white),
            child: const Text('Save')),
      ],
    ));
    for (final c in ctrls.values) {
      c.dispose();
    }
  }

  Widget _chip(String t, Color c) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
            color: c.withOpacity(0.12),
            borderRadius: BorderRadius.circular(6)),
        child: Text(t,
            style:
                TextStyle(color: c, fontSize: 11, fontWeight: FontWeight.w700)),
      );

  Widget _btn(String label, IconData icon, Color color, VoidCallback? onTap,
          {bool filled = false}) =>
      GestureDetector(
        onTap: _busy ? null : onTap,
        child: Opacity(
          opacity: (_busy || onTap == null) ? 0.5 : 1,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: filled ? color : color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: color.withOpacity(filled ? 1 : 0.4)),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 16, color: filled ? Colors.white : color),
              const SizedBox(width: 7),
              Text(label,
                  style: TextStyle(
                      color: filled ? Colors.white : color,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final shown = _shown;
    final Widget body = _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primary))
          : Padding(
              padding: const EdgeInsets.all(20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                // Format explanation
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: C.card,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: C.cardBorder),
                  ),
                  child: Row(children: [
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Text('12341234-GY-31',
                              style: TextStyle(
                                  color: AppColors.green,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  fontFamily: 'monospace')),
                          const SizedBox(height: 4),
                          Text(
                              'article code  -  colour  -  size.  All colours and '
                              'sizes of one article start with the same number. '
                              'Old barcodes keep scanning.',
                              style:
                                  TextStyle(color: C.textSub, fontSize: 12)),
                        ])),
                  ]),
                ),
                const SizedBox(height: 12),
                Wrap(spacing: 10, runSpacing: 10, children: [
                  _btn(
                      _oldTotal == 0
                          ? 'All converted'
                          : 'Convert all ($_oldTotal)',
                      Icons.auto_fix_high_rounded,
                      AppColors.primary,
                      _oldTotal == 0
                          ? null
                          : () => _convert(what: 'ALL articles'),
                      filled: true),
                  _btn('Colour codes', Icons.palette_rounded,
                      AppColors.purple, _colourCodes),
                  _btn('Make missing barcodes', Icons.qr_code_2_rounded,
                      AppColors.green, () async {
                    await Get.find<ProductsController>()
                        .generateMissingBarcodes();
                    _load();
                  }),
                ]),
                if (_noArticle > 0) ...[
                  const SizedBox(height: 8),
                  Text(
                      '$_noArticle products have no article (grocery-type items) — '
                      'they keep their normal barcodes.',
                      style: TextStyle(color: C.textMuted, fontSize: 11.5)),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  style: TextStyle(color: C.text, fontSize: 13),
                  decoration: InputDecoration(
                    hintText: 'Search article, or scan / type a barcode...',
                    hintStyle: TextStyle(color: C.textMuted, fontSize: 13),
                    prefixIcon:
                        Icon(Icons.search_rounded, color: C.textSub, size: 18),
                    filled: true,
                    fillColor: C.card,
                    isDense: true,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: C.cardBorder)),
                  ),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: shown.isEmpty
                      ? Center(
                          child: Text(
                              _all.isEmpty
                                  ? 'No articles yet. Receive stock or add shoes with an article number.'
                                  : 'Nothing found.',
                              style: TextStyle(color: C.textSub)))
                      : Container(
                          decoration: BoxDecoration(
                            color: C.card,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: C.cardBorder),
                          ),
                          child: ListView.separated(
                            itemCount: shown.length,
                            separatorBuilder: (_, __) =>
                                Divider(color: C.cardBorder, height: 1),
                            itemBuilder: (_, i) {
                              final a = shown[i];
                              return InkWell(
                                onTap: () => _showArticle(a),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 10),
                                  child: Row(children: [
                                    Expanded(
                                        flex: 3,
                                        child: Text(a.article,
                                            style: TextStyle(
                                                color: C.text,
                                                fontSize: 14,
                                                fontWeight: FontWeight.w800))),
                                    Expanded(
                                        flex: 2,
                                        child: Text(
                                            a.articleCode.isEmpty
                                                ? '—'
                                                : a.articleCode,
                                            style: TextStyle(
                                                color: C.textSub,
                                                fontSize: 12.5,
                                                fontFamily: 'monospace'))),
                                    Expanded(
                                        flex: 2,
                                        child: Text(
                                            '${a.variants} sizes/colours',
                                            style: TextStyle(
                                                color: C.textSub,
                                                fontSize: 12))),
                                    Expanded(
                                        flex: 2,
                                        child: Text(
                                            '${a.stock.toStringAsFixed(0)} in stock',
                                            style: TextStyle(
                                                color: C.textSub,
                                                fontSize: 12))),
                                    a.allNew
                                        ? _chip('New format', AppColors.green)
                                        : _chip('${a.oldFormat} old',
                                            AppColors.orange),
                                    const SizedBox(width: 10),
                                    if (!a.allNew)
                                      TextButton(
                                          onPressed: _busy
                                              ? null
                                              : () => _convert(
                                                  articles: [a.article],
                                                  what: 'article ${a.article}'),
                                          child: const Text('Convert')),
                                  ]),
                                ),
                              );
                            },
                          ),
                        ),
                ),
              ]),
            );

    if (widget.embedded) {
      return Material(color: C.bg, child: body);
    }
    return Scaffold(
      backgroundColor: C.bg,
      appBar: AppBar(
        backgroundColor: C.sidebar,
        elevation: 0,
        iconTheme: IconThemeData(color: C.text),
        title: Text('Barcodes',
            style: TextStyle(
                color: C.text, fontSize: 17, fontWeight: FontWeight.w800)),
      ),
      body: body,
    );
  }
}
