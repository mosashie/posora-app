import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:posora/src/controllers/pos_controller.dart';
import 'package:posora/src/models/app_models.dart';
import 'package:posora/src/theme/ai_app_theme.dart';

class PosProductPanel extends StatelessWidget {
  PosProductPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<PosController>();

    return Container(
      color: C.bg,
      child: Column(
        children: [
          // Search bar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
            child: TextField(
              controller: ctrl.searchController,
              onChanged: (v) => ctrl.searchQuery.value = v,
              style:
                  TextStyle(color: C.text, fontSize: 14),
              decoration: InputDecoration(
                hintText: 'Search products by name...',
                hintStyle:
                    TextStyle(color: C.textMuted, fontSize: 14),
                prefixIcon: Icon(Icons.search_rounded,
                    color: C.textSub, size: 18),
                suffixIcon: Obx(() => ctrl.searchQuery.value.isNotEmpty
                    ? GestureDetector(
                        onTap: () {
                          ctrl.searchController.clear();
                          ctrl.searchQuery.value = '';
                        },
                        child: Icon(Icons.close_rounded,
                            color: C.textSub, size: 16),
                      )
                    : const SizedBox.shrink()),
                filled: true,
                fillColor: C.card,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide:
                      BorderSide(color: C.cardBorder, width: 1),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide:
                      BorderSide(color: C.cardBorder, width: 1),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide:
                      const BorderSide(color: AppColors.primary, width: 1.5),
                ),
              ),
            ),
          ),

          // Category tabs
          Obx(() => SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Row(
                  children: ctrl.categories.map((cat) {
                    final isSelected = ctrl.selectedCategory.value == cat;
                    return GestureDetector(
                      onTap: () => ctrl.selectedCategory.value = cat,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        margin: const EdgeInsets.only(right: 8),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 7),
                        decoration: BoxDecoration(
                          color:
                              isSelected ? AppColors.primary : C.card,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: isSelected
                                ? AppColors.primary
                                : C.cardBorder,
                            width: 1,
                          ),
                        ),
                        child: Text(
                          cat,
                          style: TextStyle(
                            color: isSelected
                                ? Colors.white
                                : C.textSub,
                            fontSize: 12,
                            fontWeight:
                                isSelected ? FontWeight.w600 : FontWeight.w400,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              )),

          // Product Grid
          Expanded(
            child: Obx(() {
              final products = ctrl.filteredProducts;
              if (products.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('🔍', style: TextStyle(fontSize: 40)),
                      const SizedBox(height: 12),
                      Text('No products found',
                          style: TextStyle(
                              color: C.textSub, fontSize: 14)),
                    ],
                  ),
                );
              }
              return GridView.builder(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 180,
                  mainAxisExtent: 130,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                ),
                itemCount: products.length,
                itemBuilder: (_, i) => _ProductCard(product: products[i]),
              );
            }),
          ),
        ],
      ),
    );
  }
}

class _ProductCard extends StatefulWidget {
  final ProductModel product;
  const _ProductCard({required this.product});

  @override
  State<_ProductCard> createState() => _ProductCardState();
}

class _ProductCardState extends State<_ProductCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _anim;
  late Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 120));
    _scale = Tween(begin: 1.0, end: 0.93)
        .animate(CurvedAnimation(parent: _anim, curve: Curves.easeOut));
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<PosController>();
    final isOutOfStock = widget.product.stock == 0;

    return GestureDetector(
      onTapDown: (_) => _anim.forward(),
      onTapUp: (_) {
        _anim.reverse();
        if (!isOutOfStock) ctrl.addToCart(widget.product);
      },
      onTapCancel: () => _anim.reverse(),
      child: ScaleTransition(
        scale: _scale,
        child: Obx(() {
          final inCart = ctrl.cart
              .firstWhereOrNull((i) => i.product.id == widget.product.id);
          final qty = inCart?.quantity ?? 0;

          return Container(
            decoration: BoxDecoration(
              color:
                  qty > 0 ? AppColors.primary.withOpacity(0.1) : C.card,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: qty > 0
                    ? AppColors.primary.withOpacity(0.5)
                    : C.cardBorder,
                width: qty > 0 ? 1.5 : 1,
              ),
            ),
            child: Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.product.emoji,
                          style: const TextStyle(fontSize: 28)),
                      const Spacer(),
                      Text(
                        widget.product.name,
                        style: TextStyle(
                          color: isOutOfStock
                              ? C.textMuted
                              : C.text,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          height: 1.3,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Rs ${widget.product.price.toStringAsFixed(0)}',
                            style: TextStyle(
                              color: isOutOfStock
                                  ? C.textMuted
                                  : AppColors.green,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'Stock: ${widget.product.stock}',
                            style: TextStyle(
                              color: widget.product.stock < 5
                                  ? AppColors.orange
                                  : C.textMuted,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (qty > 0)
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text(
                          '$qty',
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ),
                if (isOutOfStock)
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.5),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Center(
                        child: Text(
                          'Out of\nStock',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              color: Colors.white54,
                              fontSize: 11,
                              fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        }),
      ),
    );
  }
}
