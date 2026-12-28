import 'dart:async';
import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:posora/db/barcode_dao.dart';
import 'package:posora/db/database_helper.dart';
import 'package:posora/db/database_services.dart';
import 'package:posora/src/controllers/pos_controller.dart';
import 'package:posora/src/models/app_models.dart';
import 'package:posora/src/services/colour_code_service.dart';
import 'package:posora/src/utils/article_barcode.dart';
import 'package:posora/src/utils/barcode_utils.dart';
import 'package:posora/utils/utils.dart';

class ProductsController extends GetxController {
  final _db = DatabaseService.instance;
  StreamSubscription<String>? _sub;

  final categories = <CategoryModel>[].obs;
  final products = <ProductModel>[].obs;
  final selectedTab = 0.obs;
  final selectedCategoryFilter = 'All'.obs;
  final searchQuery = ''.obs;
  final isLoading = false.obs;

  final searchController = TextEditingController();

  @override
  void onInit() {
    super.onInit();
    loadAll();
    // Reload when products change from any source (returns, POS sales)
    _sub = _db.onDataChange.listen((table) {
      if (table == 'products') loadAll();
    });
  }

  @override
  void onClose() {
    _sub?.cancel();
    searchController.dispose();
    super.onClose();
  }

  Future<void> loadAll() async {
    isLoading.value = true;
    try {
      final cats = await _db.getCategories();
      final prods = await _db.getProducts();
      categories.assignAll(cats);
      products.assignAll(prods);
    } finally {
      isLoading.value = false;
    }
  }

  List<ProductModel> get filteredProducts {
    var list = products.toList();
    if (selectedCategoryFilter.value != 'All') {
      list = list
          .where((p) => p.categoryId == selectedCategoryFilter.value)
          .toList();
    }
    if (searchQuery.value.isNotEmpty) {
      final q = searchQuery.value.toLowerCase();
      list = list
          .where((p) =>
              p.name.toLowerCase().contains(q) ||
              p.article.toLowerCase().contains(q) ||
              p.brand.toLowerCase().contains(q) ||
              p.sku.toLowerCase().contains(q) ||
              p.barcode.contains(q))
          .toList();
    }
    return list;
  }

  String categoryName(String id) =>
      categories.firstWhereOrNull((c) => c.id == id)?.name ?? 'Unknown';
  String categoryEmoji(String id) =>
      categories.firstWhereOrNull((c) => c.id == id)?.emoji ?? '📦';
  int productCountForCategory(String id) =>
      products.where((p) => p.categoryId == id).length;
  String generateId() => newId();

  // ── Products CRUD ─────────────────────────────────────────────────────────

  Future<void> addProduct(ProductModel p) async {
    await _db.saveProduct(p);
    ColourCodeService.instance.ensure(p.color);
    products.add(p);
    _refreshPos();
    _snack('✅ Added', '"${p.name}" added');
  }

  /// Adds one product per size (same article / colour / price), each with its
  /// own stock and its own generated barcode. One snackbar for the lot.
  Future<List<ProductModel>> addProductSizes(
      ProductModel base, List<String> sizes) async {
    final used = _usedBarcodes();
    final out = <ProductModel>[];
    // Shoe-type article → new format 12341234-GY-31 (one article code for
    // all sizes). No article → the old in-store EAN-13.
    final hasArticle = base.article.trim().isNotEmpty;
    var articleCode = '';
    final colours = ColourCodeService.instance.snapshot;
    if (hasArticle) {
      articleCode =
          await BarcodeDao.instance.articleCodeForText(base.article);
      final db = await DatabaseHelper.instance.database;
      used.addAll(await BarcodeDao.instance.usedBarcodes(db));
    }
    for (final s in sizes) {
      final code = hasArticle
          ? ArticleBarcode.unique(
              ArticleBarcode.build(articleCode, base.color, s, colours), used)
          : BarcodeUtils.generateEan13(used);
      used.add(code);
      final p = base.copyWith(size: s, barcode: code);
      final named = ProductModel(
        id: generateId(),
        name: composeName(base.name, base.color, s),
        categoryId: p.categoryId,
        price: p.price,
        costPrice: p.costPrice,
        stock: p.stock,
        lowStockAlert: p.lowStockAlert,
        emoji: p.emoji,
        isActive: p.isActive,
        barcode: code,
        unit: p.unit,
        expiryDate: p.expiryDate,
        createdAt: base.createdAt,
        updatedAt: base.updatedAt,
        article: p.article,
        color: p.color,
        size: s,
        articleCode: articleCode,
      );
      await _db.saveProduct(named);
      products.add(named);
      out.add(named);
    }
    ColourCodeService.instance.ensure(base.color);
    _refreshPos();
    _snack('✅ Added', '${out.length} sizes added (each has its own barcode)');
    return out;
  }

  /// "Clarks Kids - BROWN - 5": the name POS, receipts and search all show.
  static String composeName(String base, String color, String size) {
    final parts = <String>[base.trim()];
    if (color.trim().isNotEmpty) parts.add(color.trim());
    if (size.trim().isNotEmpty) parts.add(size.trim());
    return parts.join(' - ');
  }

  Future<void> updateProduct(ProductModel updated) async {
    await _db.updateProduct(updated);
    ColourCodeService.instance.ensure(updated.color);
    final idx = products.indexWhere((p) => p.id == updated.id);
    if (idx != -1) {
      products[idx] = updated;
      products.refresh();
    }
    _refreshPos();
    _snack('✅ Saved', '"${updated.name}" updated');
  }

  // ── Barcodes ──────────────────────────────────────────────────────────────

  Set<String> _usedBarcodes({String? exceptId}) => products
      .where((p) => p.id != exceptId && p.barcode.isNotEmpty)
      .map((p) => p.barcode)
      .toSet();

  /// A fresh in-store EAN-13 that no other product uses.
  String newUniqueBarcode({String? exceptId}) =>
      BarcodeUtils.generateEan13(_usedBarcodes(exceptId: exceptId));

  /// New-format barcode for one size + colour of an article:  12341234-GY-31.
  /// Every colour and size of the same article gets the same first part.
  Future<String> newVariantBarcode({
    required String article,
    required String color,
    required String size,
    String? exceptId,
  }) async {
    final db = await DatabaseHelper.instance.database;
    final articleCode = await BarcodeDao.instance.articleCodeForText(article);
    final used = await BarcodeDao.instance.usedBarcodes(db);
    if (exceptId != null) {
      final own = products.firstWhereOrNull((p) => p.id == exceptId);
      if (own != null) used.remove(own.barcode);
    }
    final base = ArticleBarcode.build(
        articleCode, color, size, ColourCodeService.instance.snapshot);
    return ArticleBarcode.unique(base, used);
  }

  /// Name of the OTHER product already using [code], or null if it's free.
  String? barcodeOwner(String code, {String? exceptId}) => products
      .firstWhereOrNull((p) => p.id != exceptId && p.barcode == code)
      ?.name;

  /// Gives [p] a barcode (and saves it) if it has none. Returns the product.
  Future<ProductModel> ensureBarcode(ProductModel p) async {
    if (p.barcode.isNotEmpty) return p;
    final code = p.article.trim().isNotEmpty
        ? await newVariantBarcode(
            article: p.article, color: p.color, size: p.size, exceptId: p.id)
        : newUniqueBarcode(exceptId: p.id);
    final updated = p.copyWith(barcode: code);
    await _db.updateProduct(updated);
    final idx = products.indexWhere((x) => x.id == p.id);
    if (idx != -1) {
      products[idx] = updated;
      products.refresh();
    }
    _refreshPos();
    return updated;
  }

  /// Bulk: gives every product that has no barcode a new one.
  /// Returns how many were generated.
  Future<int> generateMissingBarcodes() async {
    final missing = products.where((p) => p.barcode.isEmpty).toList();
    if (missing.isEmpty) {
      _snack('Barcodes', 'Every product already has a barcode');
      return 0;
    }
    final used = _usedBarcodes();
    for (final p in missing) {
      final code = p.article.trim().isNotEmpty
          ? await newVariantBarcode(
              article: p.article, color: p.color, size: p.size, exceptId: p.id)
          : BarcodeUtils.generateEan13(used);
      used.add(code);
      final updated = p.copyWith(barcode: code);
      await _db.updateProduct(updated);
      final idx = products.indexWhere((x) => x.id == p.id);
      if (idx != -1) products[idx] = updated;
    }
    products.refresh();
    _refreshPos();
    _snack('✅ Barcodes ready', '${missing.length} products got a new barcode');
    return missing.length;
  }

  Future<void> deleteProduct(String id) async {
    final name = products.firstWhereOrNull((p) => p.id == id)?.name ?? '';
    await _db.deleteProduct(id);
    products.removeWhere((p) => p.id == id);
    _snack('🗑 Deleted', '"$name" removed');
  }

  Future<void> toggleProduct(String id) async {
    final p = products.firstWhereOrNull((p) => p.id == id);
    if (p == null) return;
    final updated = p.copyWith(isActive: !p.isActive);
    await _db.updateProduct(updated);
    final idx = products.indexOf(p);
    products[idx] = updated;
    products.refresh();
  }

  Future<void> adjustStock(String id, int delta) async {
    final p = products.firstWhereOrNull((p) => p.id == id);
    if (p == null) return;
    // final newStock = (p.stock + delta).clamp(0, 99999);
    final double newStock = (p.stock + delta).clamp(0.0, 99999.0);
    await _db.updateProductStock(id, newStock);
    final idx = products.indexOf(p);
    products[idx] = p.copyWith(stock: newStock);
    products.refresh();
  }

  // ── Categories CRUD ───────────────────────────────────────────────────────

  Future<void> addCategory(CategoryModel c) async {
    await _db.saveCategory(c);
    categories.add(c);
    _snack('✅ Added', '"${c.name}" created');
  }

  Future<void> updateCategory(CategoryModel updated) async {
    await _db.updateCategory(updated);
    final idx = categories.indexWhere((c) => c.id == updated.id);
    if (idx != -1) {
      categories[idx] = updated;
      categories.refresh();
    }
  }

  Future<void> deleteCategory(String id) async {
    final hasProds = products.any((p) => p.categoryId == id);
    if (hasProds) {
      Get.snackbar('⚠️ Cannot Delete', 'Move products out first',
          backgroundColor: const Color(0xFF2A1A1A),
          colorText: const Color(0xFFFFB020));
      return;
    }
    await _db.deleteCategory(id);
    categories.removeWhere((c) => c.id == id);
    _snack('🗑 Deleted', 'Category removed');
  }

  void _refreshPos() {
    // Keep POS product list in sync when products change
    try {
      Get.find<PosController>().refreshProducts();
    } catch (_) {
      // PosController not yet registered — ignore
    }
  }

  void _snack(String t, String m) => Get.snackbar(t, m,
      backgroundColor: const Color(0xFF1C2333),
      colorText: const Color(0xFFE8EAF0),
      duration: const Duration(seconds: 2));
}
