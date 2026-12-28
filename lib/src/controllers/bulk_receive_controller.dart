// lib/src/controllers/bulk_receive_controller.dart
//
// State for the Bulk Stock Receiving screen. The draft (cartons → articles →
// colours → size quantities) is plain mutable objects; `touch()` tells the
// summary to recompute. Nothing touches the database until the final Save.

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:posora/db/receiving_dao.dart';
import 'package:posora/src/controllers/pos_controller.dart';
import 'package:posora/src/controllers/product_controller.dart';
import 'package:posora/src/controllers/supplier_controller.dart';
import 'package:posora/src/models/app_models.dart' show ProductModel;
import 'package:posora/src/models/receiving_models.dart';
import 'package:posora/src/theme/ai_app_theme.dart';
import 'package:posora/src/views/stock/label_batch_dialog.dart';
import 'package:posora/src/views/stock/receive_review_dialog.dart';

class BulkReceiveController extends GetxController {
  static const genders = ['Men', 'Women', 'Boys', 'Girls', 'Kids', 'Unisex'];

  // ── Shipment info ─────────────────────────────────────────────────────────
  final supplierId = RxnString();
  final invoiceCtrl = TextEditingController();
  final warehouseCtrl = TextEditingController(text: 'Main Store');
  final notesCtrl = TextEditingController();
  final receiveDate = DateTime.now().obs;
  final addToSupplier = false.obs;

  // ── Draft ─────────────────────────────────────────────────────────────────
  final cartons = <DraftCarton>[].obs;

  /// Bumped on every keystroke that changes a quantity / price, so the
  /// summary and row totals recompute without rebuilding the whole form.
  final tick = 0.obs;

  final saving = false.obs;

  /// carton id → true while its details are hidden (arrow on the carton).
  final collapsed = <String, bool>{}.obs;

  void toggleCarton(DraftCarton c) => collapsed[c.id] = !(collapsed[c.id] == true);

  @override
  void onInit() {
    super.onInit();
    _newDraft();
  }

  @override
  void onClose() {
    invoiceCtrl.dispose();
    warehouseCtrl.dispose();
    notesCtrl.dispose();
    super.onClose();
  }

  void touch() => tick.value++;

  void _newDraft() {
    cartons.clear();
    collapsed.clear();
    addCarton();
  }

  /// Clears everything for the next shipment.
  void resetAll() {
    supplierId.value = null;
    invoiceCtrl.clear();
    warehouseCtrl.text = 'Main Store';
    notesCtrl.clear();
    receiveDate.value = DateTime.now();
    addToSupplier.value = false;
    _newDraft();
    touch();
  }

  // ── Editing the draft ─────────────────────────────────────────────────────

  DraftArticle _newArticle() {
    final a = DraftArticle();
    // Carry the last article's category / gender / sizes so a box of similar
    // shoes needs less typing.
    final last = cartons.isNotEmpty && cartons.last.articles.isNotEmpty
        ? cartons.last.articles.last
        : null;
    if (last != null) {
      a.categoryId = last.categoryId;
      a.gender = last.gender;
      a.sizes = List<String>.from(last.sizes);
    } else {
      final cats = Get.find<ProductsController>().categories;
      if (cats.isNotEmpty) a.categoryId = cats.first.id;
    }
    a.colours.add(DraftColour());
    return a;
  }

  void addCarton() {
    // the cartons that are done fold up, so the new one is easy to reach
    for (final old in cartons) {
      collapsed[old.id] = true;
    }
    final c = DraftCarton();
    c.articles.add(_newArticle());
    cartons.add(c);
  }

  // ── Old article → new receipt (Products → Scan → Receive stock) ──────────

  static bool _blank(DraftArticle a) =>
      a.articleNo.trim().isEmpty &&
      a.name.trim().isEmpty &&
      a.brand.trim().isEmpty &&
      a.totalQty == 0 &&
      a.colours.every((c) => c.name.trim().isEmpty);

  /// Puts an article that is already in the shop into the draft with all its
  /// old details (article no., brand, name, category, gender, prices, sizes
  /// and colours). Only the quantities are left to type.
  void prefillFromArticle(List<ProductModel> variants) {
    if (variants.isEmpty) return;
    final latest = variants.reduce((a, b) => a.updatedAt.isAfter(b.updatedAt) ? a : b);
    final first = variants.first;

    final a = DraftArticle();
    a.articleNo = first.article.trim();
    a.brand = latest.brand.trim();

    var base = latest.name;
    for (final t in [latest.size.trim(), latest.color.trim()]) {
      if (t.isNotEmpty && base.endsWith(' - $t')) {
        base = base.substring(0, base.length - t.length - 3);
      }
    }
    if (a.brand.isNotEmpty &&
        base.toLowerCase().startsWith(a.brand.toLowerCase())) {
      base = base.substring(a.brand.length).trim();
    }
    a.name = base.trim();

    a.categoryId = latest.categoryId;
    if (genders.contains(latest.gender)) a.gender = latest.gender;
    a.cost = latest.costPrice;
    a.price = latest.price;

    final sizes = <String>{
      for (final p in variants)
        if (p.size.trim().isNotEmpty) p.size.trim()
    }.toList()
      ..sort(compareSizes);
    a.sizes = sizes;

    final seen = <String>{};
    for (final p in variants) {
      final n = p.color.trim();
      if (n.isEmpty || !seen.add(n.toLowerCase())) continue;
      a.colours.add(DraftColour()..name = n);
    }
    if (a.colours.isEmpty) a.colours.add(DraftColour());

    if (cartons.length == 1 &&
        cartons.first.articles.length == 1 &&
        _blank(cartons.first.articles.first)) {
      cartons.first.articles[0] = a; // still the empty first line → replace
    } else {
      cartons.last.articles.add(a);
      collapsed[cartons.last.id] = false;
    }
    cartons.refresh();
    touch();
  }

  void removeCarton(DraftCarton c) {
    if (cartons.length <= 1) return;
    cartons.remove(c);
    touch();
  }

  void addArticle(DraftCarton c) {
    c.articles.add(_newArticle());
    cartons.refresh();
  }

  void removeArticle(DraftCarton c, DraftArticle a) {
    c.articles.remove(a);
    cartons.refresh();
    touch();
  }

  void addColour(DraftArticle a) {
    a.colours.add(DraftColour());
    cartons.refresh();
  }

  void removeColour(DraftArticle a, DraftColour c) {
    a.colours.remove(c);
    cartons.refresh();
    touch();
  }

  void setSizes(DraftArticle a, List<String> sizes) {
    a.sizes = sizes;
    cartons.refresh();
    touch();
  }

  // ── Totals ────────────────────────────────────────────────────────────────

  /// One line per carton / article / colour / size that has a quantity.
  List<ReceiveLine> buildLines() {
    final out = <ReceiveLine>[];
    for (var ci = 0; ci < cartons.length; ci++) {
      for (final a in cartons[ci].articles) {
        for (final col in a.colours) {
          for (final s in a.sizes) {
            final q = col.qty[s] ?? 0;
            if (q <= 0) continue;
            out.add(ReceiveLine(
              cartonNo: ci + 1,
              articleNo: a.articleNo.trim(),
              name: a.baseName,
              brand: a.brand.trim(),
              categoryId: a.categoryId,
              gender: a.gender,
              color: col.name.trim(),
              size: s,
              qty: q,
              cost: a.cost,
              price: a.price,
            ));
          }
        }
      }
    }
    return out;
  }

  int get totalCartons {
    final set = <int>{};
    for (final l in buildLines()) {
      set.add(l.cartonNo);
    }
    return set.length;
  }

  int get totalArticles =>
      buildLines().map((l) => l.articleNo.toLowerCase()).toSet().length;
  int get totalVariants => buildLines().map((l) => l.key).toSet().length;
  int get totalPairs => buildLines().fold(0, (s, l) => s + l.qty);
  double get totalAmount =>
      buildLines().fold(0.0, (s, l) => s + l.qty * l.cost);
  int get totalLabels => totalPairs; // one label per physical pair

  // ── Validation ────────────────────────────────────────────────────────────

  /// null = OK, otherwise a message that says exactly what to fix.
  String? validate() {
    var any = false;
    for (var ci = 0; ci < cartons.length; ci++) {
      for (var ai = 0; ai < cartons[ci].articles.length; ai++) {
        final a = cartons[ci].articles[ai];
        if (a.totalQty == 0) continue; // empty articles are ignored
        any = true;
        final where = 'Carton ${ci + 1} · Article ${ai + 1}';
        if (a.articleNo.trim().isEmpty) return '$where: enter the article number';
        if (a.baseName.isEmpty) return '$where: enter the product name or brand';
        if (a.categoryId.isEmpty) return '$where: choose a category';
        if (a.cost <= 0) return '$where: enter the purchase price';
        if (a.price <= 0) return '$where: enter the sale price';
        if (a.price < a.cost) {
          return '$where: sale price is lower than the purchase price';
        }
        for (final c in a.colours) {
          final hasQty = a.sizes.any((s) => (c.qty[s] ?? 0) > 0);
          if (hasQty && c.name.trim().isEmpty) {
            return '$where: a colour row has quantities but no colour name';
          }
        }
      }
    }
    if (!any) {
      return 'Enter at least one quantity in a size grid before saving.';
    }
    return null;
  }

  // ── Review → Save ─────────────────────────────────────────────────────────

  String get _supplierName {
    final id = supplierId.value;
    if (id == null) return '';
    final s =
        Get.find<SupplierController>().suppliers.firstWhereOrNull((x) => x.id == id);
    return s?.name ?? '';
  }

  Future<void> reviewAndSave() async {
    if (saving.value) return;
    final err = validate();
    if (err != null) {
      _error('Check the form', err);
      return;
    }
    final lines = buildLines();
    saving.value = true;
    try {
      final plans = await ReceivingDao.instance.plan(lines);
      saving.value = false;

      final overrides = await showReceiveReviewDialog(
        plans: plans,
        totalCartons: totalCartons,
        totalPairs: totalPairs,
        totalAmount: totalAmount,
        supplierName: _supplierName,
      );
      if (overrides == null) return; // cancelled

      saving.value = true;
      final result = await ReceivingDao.instance.receive(ReceiveRequest(
        supplierId: supplierId.value,
        supplierName: _supplierName,
        invoiceNo: invoiceCtrl.text.trim(),
        receiveDate: receiveDate.value,
        cartons: totalCartons,
        warehouse: warehouseCtrl.text.trim(),
        notes: notesCtrl.text.trim(),
        addToSupplierBalance: addToSupplier.value && supplierId.value != null,
        lines: lines,
        barcodeOverrides: overrides,
      ));

      await _refreshApp();
      resetAll();
      Get.snackbar('✅ Stock received',
          '${result.receiptNo}: ${result.totalPairs} pairs · '
          '${result.newProducts} new, ${result.updatedProducts} updated',
          backgroundColor: const Color(0xFF0D2E1F),
          colorText: AppColors.green,
          duration: const Duration(seconds: 4));
      saving.value = false;
      await showLabelBatchDialog(
        title: 'Print labels — ${result.receiptNo}',
        variants: result.variants,
      );
    } on ReceiveException catch (e) {
      _error('Could not save', e.message);
    } catch (e) {
      _error('Could not save', e.toString());
    } finally {
      saving.value = false;
    }
  }

  Future<void> _refreshApp() async {
    try {
      await Get.find<ProductsController>().loadAll();
    } catch (_) {}
    try {
      await Get.find<PosController>().refreshProducts();
    } catch (_) {}
    try {
      await Get.find<SupplierController>().load();
    } catch (_) {}
  }

  void _error(String t, String m) => Get.snackbar(t, m,
      backgroundColor: C.card,
      colorText: AppColors.red,
      duration: const Duration(seconds: 5));
}
