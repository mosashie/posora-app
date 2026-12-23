import 'dart:async';
import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:posora/db/database_services.dart';
import 'package:posora/src/controllers/pos_controller.dart';
import 'package:posora/src/models/app_models.dart';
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
      list = list.where((p) => p.name.toLowerCase().contains(q)).toList();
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
    products.add(p);
    _refreshPos();
    _snack('✅ Added', '"${p.name}" added');
  }

  Future<void> updateProduct(ProductModel updated) async {
    await _db.updateProduct(updated);
    final idx = products.indexWhere((p) => p.id == updated.id);
    if (idx != -1) {
      products[idx] = updated;
      products.refresh();
    }
    _refreshPos();
    _snack('✅ Saved', '"${updated.name}" updated');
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
