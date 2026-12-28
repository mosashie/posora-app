import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:posora/src/controllers/auth/auth_controller.dart';
import 'package:posora/src/controllers/product_controller.dart';
import 'package:posora/src/models/app_models.dart';
import 'package:posora/src/models/user_model.dart';

import 'package:posora/src/theme/ai_app_theme.dart';
import 'package:posora/src/utils/scanner_services.dart';
import 'package:posora/src/views/product/product_scan_tab.dart';
import 'package:posora/src/views/product/product_settings_tab.dart';
import 'package:posora/src/views/product/category_from_sheet.dart';
import 'package:posora/src/views/product/print_labels_dialog.dart';
import 'package:posora/src/views/stock/bulk_receive_screen.dart';
import 'package:posora/src/views/product/product_from_sheet.dart';
import 'package:posora/src/views/supplier/supplier_order_tab.dart';

// ✅ Body only — AppShell provides sidebar + header
//
// Tabs:  Scan · Products · Categories · Settings
// (selectedTab: 0 = Scan, 1 = Products, 2 = Categories, 3 = Settings)
class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key});

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  @override
  void initState() {
    super.initState();
    // A scan anywhere on this page opens the article on the Scan tab.
    // Typing in other boxes (search, forms) is never touched.
    ScanLookup.instance.start();
    ScanLookup.instance.clear(); // the Scan tab always starts empty
    ScannerService.to.setDefault(ScanLookup.instance.onScan,
        passThroughTextFields: true,
        scanField: ScanLookup.instance.scanFocus,
        owner: this);
  }

  @override
  void dispose() {
    ScannerService.to.clearDefault(owner: this);
    ScanLookup.instance.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<ProductsController>();
    final canEdit = AuthController.to.can(Perm.productsEdit);

    return Container(
      color: C.bg,
      child: Column(
        children: [
          // ── Sub-tab bar ─────────────────────────────────────────────────
          Container(
            color: C.bg,
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 0),
            child: Obx(() {
              final tab = ctrl.selectedTab.value;
              return Row(
                children: [
                  _Tab(
                      label: 'Scan',
                      index: kProductScanTab,
                      ctrl: ctrl,
                      icon: Icons.qr_code_scanner_rounded),
                  const SizedBox(width: 4),
                  _Tab(label: 'Products', index: kProductListTab, ctrl: ctrl),
                  const SizedBox(width: 4),
                  _Tab(
                      label: 'Categories',
                      index: kProductCategoriesTab,
                      ctrl: ctrl),
                  if (canEdit) ...[
                    const SizedBox(width: 4),
                    _Tab(
                        label: 'Settings',
                        index: kProductSettingsTab,
                        ctrl: ctrl,
                        icon: Icons.tune_rounded),
                  ],
                  const Spacer(),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: tab == kProductListTab
                        ? _productActions(context, ctrl)
                        : tab == kProductCategoriesTab
                            ? _categoryAction(context)
                            : const SizedBox.shrink(),
                  ),
                ],
              );
            }),
          ),
          Divider(color: C.cardBorder, height: 1),

          // ── Quick stats ─────────────────────────────────────────────────
          Obx(() => (ctrl.selectedTab.value != kProductListTab &&
                  ctrl.selectedTab.value != kProductCategoriesTab)
              ? const SizedBox.shrink()
              : Padding(
                padding: const EdgeInsets.fromLTRB(24, 10, 24, 4),
                child: Row(children: [
                  _chip('${ctrl.products.length} Products', AppColors.primary),
                  const SizedBox(width: 8),
                  _chip(
                      '${ctrl.categories.length} Categories', AppColors.green),
                  const SizedBox(width: 8),
                  if (ctrl.products.where((p) => p.stock == 0).isNotEmpty)
                    _chip(
                      '${ctrl.products.where((p) => p.stock == 0).length} Out of Stock',
                      AppColors.red,
                    ),
                ]),
              )),

          // ── Body ────────────────────────────────────────────────────────
          Expanded(
            child: Obx(() {
              switch (ctrl.selectedTab.value) {
                case kProductListTab:
                  return _ProductsList();
                case kProductCategoriesTab:
                  return _CategoriesGrid();
                case kProductSettingsTab:
                  return canEdit
                      ? const ProductSettingsTab()
                      : const ProductScanTab();
                default:
                  return const ProductScanTab();
              }
            }),
          ),
        ],
      ),
    );
  }

  Widget _productActions(BuildContext ctx, ProductsController ctrl) => Row(
        children: [
          SizedBox(
            width: 200,
            child: TextField(
              controller: ctrl.searchController,
              onChanged: (v) => ctrl.searchQuery.value = v,
              style: TextStyle(color: C.text, fontSize: 13),
              decoration: InputDecoration(
                hintText: 'Search products...',
                hintStyle: TextStyle(color: C.textMuted, fontSize: 13),
                prefixIcon:
                    Icon(Icons.search_rounded, color: C.textSub, size: 16),
                filled: true,
                fillColor: C.card,
                contentPadding: const EdgeInsets.symmetric(vertical: 9),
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
          if (AuthController.to.can(Perm.stockReceive)) ...[
            const SizedBox(width: 10),
            _outlineBtn('Receive Stock', Icons.inventory_2_rounded,
                () => Get.to(() => const BulkReceiveScreen())),
          ],
          if (AuthController.to.can(Perm.productsEdit)) ...[
            const SizedBox(width: 10),
            _addBtn('+ Add Product', () => _openProductSheet(ctx)),
          ],
        ],
      );

  Widget _outlineBtn(String label, IconData icon, VoidCallback onTap) =>
      GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: C.card,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: C.cardBorder),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 14, color: C.textSub),
            const SizedBox(width: 6),
            Text(label,
                style: TextStyle(
                    color: C.text, fontSize: 12, fontWeight: FontWeight.w600)),
          ]),
        ),
      );

  Widget _categoryAction(BuildContext ctx) =>
      _addBtn('+ Add Category', () => _openCategorySheet(ctx));

  Widget _addBtn(String label, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(label,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w600)),
        ),
      );

  Widget _chip(String label, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Text(label,
            style: TextStyle(
                color: color, fontSize: 11, fontWeight: FontWeight.w600)),
      );

  void _openProductSheet(BuildContext ctx) => showModalBottomSheet(
        context: ctx,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => const ProductFormSheet(),
      );

  void _openCategorySheet(BuildContext ctx) => showModalBottomSheet(
        context: ctx,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => const CategoryFormSheet(),
      );
}

// ─── Tab widget ───────────────────────────────────────────────────────────────

class _Tab extends StatelessWidget {
  final String label;
  final int index;
  final ProductsController ctrl;
  final IconData? icon;

  _Tab(
      {required this.label,
      required this.index,
      required this.ctrl,
      this.icon});

  @override
  Widget build(BuildContext context) {
    final isActive = ctrl.selectedTab.value == index;
    return GestureDetector(
      onTap: () => ctrl.selectedTab.value = index,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: isActive ? AppColors.primary : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[
            Icon(icon,
                size: 15, color: isActive ? AppColors.primary : C.textSub),
            const SizedBox(width: 6),
          ],
          Text(label,
              style: TextStyle(
                color: isActive ? AppColors.primary : C.textSub,
                fontSize: 13,
                fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
              )),
        ]),
      ),
    );
  }
}

// ─── Products list ────────────────────────────────────────────────────────────

class _ProductsList extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<ProductsController>();

    return Column(
      children: [
        // Category filter chips
        Obx(() => SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
              child: Row(
                children: [
                  _FilterChip(label: 'All', id: 'All', ctrl: ctrl),
                  ...ctrl.categories.map(
                    (c) => _FilterChip(
                        label: '${c.emoji} ${c.name}', id: c.id, ctrl: ctrl),
                  ),
                ],
              ),
            )),

        // Table header
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          color: C.card.withOpacity(0.4),
          child: Row(children: [
            const SizedBox(width: 44),
            _hCell('Product', flex: 4),
            _hCell('Category', flex: 2),
            _hCell('Price', flex: 2),
            if (AuthController.to.can(Perm.productsCost)) ...[
              _hCell('Cost', flex: 2),
              _hCell('Margin', flex: 2),
            ],
            _hCell('Stock', flex: 2),
            _hCell('Status', flex: 2),
            const SizedBox(width: 120),
          ]),
        ),
        Divider(color: C.cardBorder, height: 1),

        // Rows
        Expanded(
          child: Obx(() {
            final products = ctrl.filteredProducts;
            if (products.isEmpty) {
              return Center(
                child: Text('No products found',
                    style: TextStyle(color: C.textSub)),
              );
            }
            return ListView.separated(
              itemCount: products.length,
              separatorBuilder: (_, __) =>
                  Divider(color: C.cardBorder, height: 1),
              itemBuilder: (_, i) => _ProductRow(product: products[i]),
            );
          }),
        ),
      ],
    );
  }

  Widget _hCell(String label, {int flex = 1}) => Expanded(
        flex: flex,
        child: Text(label,
            style: TextStyle(
                color: C.textSub, fontSize: 11, fontWeight: FontWeight.w600)),
      );
}

class _FilterChip extends StatelessWidget {
  final String label;
  final String id;
  final ProductsController ctrl;

  _FilterChip({required this.label, required this.id, required this.ctrl});

  @override
  Widget build(BuildContext context) {
    final isSelected = ctrl.selectedCategoryFilter.value == id;
    return GestureDetector(
      onTap: () => ctrl.selectedCategoryFilter.value = id,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary.withOpacity(0.15) : C.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? AppColors.primary : C.cardBorder,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Text(label,
            style: TextStyle(
              color: isSelected ? AppColors.primary : C.textSub,
              fontSize: 12,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
            )),
      ),
    );
  }
}

// ─── Product row ──────────────────────────────────────────────────────────────

class _ProductRow extends StatelessWidget {
  final ProductModel product;
  _ProductRow({required this.product});

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<ProductsController>();
    final isLow = product.stock <= product.lowStockAlert && product.stock > 0;
    final isOut = product.stock == 0;
    final sColor = isOut
        ? AppColors.red
        : isLow
            ? AppColors.orange
            : C.text;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
      child: Row(children: [
        // Emoji icon
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
              color: C.card, borderRadius: BorderRadius.circular(8)),
          child: Center(
              child: Text(product.emoji, style: const TextStyle(fontSize: 18))),
        ),
        const SizedBox(width: 8),

        // Name
        Expanded(
            flex: 4,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(product.name,
                    style: TextStyle(
                        color: product.isActive ? C.text : C.textMuted,
                        fontSize: 13,
                        fontWeight: FontWeight.w500)),
                if (product.barcode.isNotEmpty)
                  Text(product.barcode,
                      style: TextStyle(color: C.textMuted, fontSize: 10)),
              ],
            )),

        // Category
        Expanded(
            flex: 2,
            child: Row(children: [
              Text(ctrl.categoryEmoji(product.categoryId),
                  style: const TextStyle(fontSize: 13)),
              const SizedBox(width: 5),
              Flexible(
                child: Text(ctrl.categoryName(product.categoryId),
                    style: TextStyle(color: C.textSub, fontSize: 12),
                    overflow: TextOverflow.ellipsis),
              ),
            ])),

        // Price
        Expanded(
            flex: 2,
            child: Text('Rs ${product.price.toStringAsFixed(0)}',
                style: TextStyle(
                    color: C.text, fontSize: 13, fontWeight: FontWeight.w600))),

        if (AuthController.to.can(Perm.productsCost)) ...[
        // Cost
        Expanded(
            flex: 2,
            child: Text(
                product.costPrice > 0
                    ? 'Rs ${product.costPrice.toStringAsFixed(0)}'
                    : '—',
                style: TextStyle(color: C.textSub, fontSize: 12))),

        // Margin
        Expanded(
            flex: 2,
            child: product.margin > 0
                ? Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                        color: AppColors.green.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(4)),
                    child: Text('${product.margin.toStringAsFixed(1)}%',
                        style: const TextStyle(
                            color: AppColors.green,
                            fontSize: 11,
                            fontWeight: FontWeight.w600)))
                : Text('—', style: TextStyle(color: C.textSub, fontSize: 12))),
        ],

        // Stock
        Expanded(
            flex: 2,
            child: Row(children: [
              Text('${product.stock} ${product.unit}',
                  style: TextStyle(
                      color: sColor,
                      fontSize: 13,
                      fontWeight: FontWeight.w600)),
              if (isLow || isOut) ...[
                const SizedBox(width: 4),
                Icon(Icons.warning_amber_rounded, size: 13, color: sColor),
              ],
            ])),

        // Status toggle
        Expanded(
            flex: 2,
            child: GestureDetector(
              onTap: () {
                if (AuthController.to
                    .guard(Perm.productsEdit, action: 'change products')) {
                  ctrl.toggleProduct(product.id);
                }
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: product.isActive
                      ? AppColors.green.withOpacity(0.1)
                      : C.cardBorder.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                          color:
                              product.isActive ? AppColors.green : C.textMuted,
                          shape: BoxShape.circle)),
                  const SizedBox(width: 5),
                  Text(product.isActive ? 'Active' : 'Inactive',
                      style: TextStyle(
                          color:
                              product.isActive ? AppColors.green : C.textMuted,
                          fontSize: 11,
                          fontWeight: FontWeight.w600)),
                ]),
              ),
            )),

        // Action buttons
        SizedBox(
          width: 150,
          child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            if (AuthController.to.can(Perm.productsEdit)) ...[
            _btn(Icons.remove_rounded, AppColors.orange,
                () => ctrl.adjustStock(product.id, -1)),
            const SizedBox(width: 4),
            _btn(Icons.add_rounded, AppColors.green,
                () => ctrl.adjustStock(product.id, 1)),
            const SizedBox(width: 4),
            _btn(Icons.edit_rounded, AppColors.primary, () {
              showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.transparent,
                builder: (_) => ProductFormSheet(product: product),
              );
            }),
            const SizedBox(width: 4),
            ],
            _btn(Icons.qr_code_2_rounded, AppColors.purple, () async {
              // No barcode yet → make one and save it, then print.
              final p = await ctrl.ensureBarcode(product);
              showPrintLabelsDialog(
                name: p.name,
                price: p.price,
                unit: p.unit,
                barcode: p.barcode,
                article: p.article,
                color: p.color,
                size: p.size,
                initialCopies: p.stock.floor() < 1 ? 1 : p.stock.floor(),
              );
            }),
            if (AuthController.to.can(Perm.productsCost)) ...[
              const SizedBox(width: 4),
              _btn(Icons.compare_arrows_rounded, AppColors.orange,
                  () => showSupplierCompare(context, product.id, product.name)),
            ],
          ]),
        ),
      ]),
    );
  }

  Widget _btn(IconData icon, Color color, VoidCallback onTap) =>
      GestureDetector(
        onTap: onTap,
        child: Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(6)),
          child: Icon(icon, size: 14, color: color),
        ),
      );
}

// ─── Categories grid ──────────────────────────────────────────────────────────

class _CategoriesGrid extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<ProductsController>();
    return Obx(() {
      if (ctrl.categories.isEmpty) {
        return Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('🗂️', style: TextStyle(fontSize: 48)),
            SizedBox(height: 12),
            Text('No categories yet',
                style: TextStyle(
                    color: C.text, fontSize: 15, fontWeight: FontWeight.w700)),
          ]),
        );
      }
      return GridView.builder(
        padding: const EdgeInsets.all(24),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 260,
          mainAxisExtent: 150,
          crossAxisSpacing: 14,
          mainAxisSpacing: 14,
        ),
        itemCount: ctrl.categories.length,
        itemBuilder: (_, i) => _CatCard(category: ctrl.categories[i]),
      );
    });
  }
}

class _CatCard extends StatelessWidget {
  final CategoryModel category;
  _CatCard({required this.category});

  Color get _color {
    final h = category.color.replaceFirst('#', '');
    return Color(int.parse('FF$h', radix: 16));
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<ProductsController>();
    final count = ctrl.productCountForCategory(category.id);

    return GestureDetector(
      onTap: () => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => CategoryFormSheet(category: category),
      ),
      child: Container(
        decoration: BoxDecoration(
            color: C.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _color.withOpacity(0.3), width: 1.5)),
        child: Stack(children: [
          Positioned(
            right: -10,
            bottom: -10,
            child: Text(category.emoji,
                style: const TextStyle(fontSize: 54, color: Colors.white10)),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                    color: _color.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(10)),
                child: Center(
                    child: Text(category.emoji,
                        style: const TextStyle(fontSize: 22))),
              ),
              const Spacer(),
              Text(category.name,
                  style: TextStyle(
                      color: C.text,
                      fontSize: 14,
                      fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Row(children: [
                Container(
                    width: 7,
                    height: 7,
                    decoration:
                        BoxDecoration(color: _color, shape: BoxShape.circle)),
                const SizedBox(width: 6),
                Text('$count product${count == 1 ? '' : 's'}',
                    style: TextStyle(color: C.textSub, fontSize: 11)),
                const Spacer(),
                Icon(Icons.edit_rounded, size: 13, color: C.textMuted),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}
