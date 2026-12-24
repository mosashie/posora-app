import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:posora/src/controllers/product_controller.dart';
import 'package:posora/src/controllers/settings_controller.dart';

import 'package:posora/src/models/app_models.dart';
import 'package:posora/src/theme/ai_app_theme.dart';

class CategoryFormSheet extends StatefulWidget {
  final CategoryModel? category;
  const CategoryFormSheet({super.key, this.category});

  @override
  State<CategoryFormSheet> createState() => _CategoryFormSheetState();
}

class _CategoryFormSheetState extends State<CategoryFormSheet> {
  final ctrl = Get.find<ProductsController>();
  late final TextEditingController _nameCtrl;
  String _emoji = '📦';
  late final List<String> _emojis;
  String _color = '#4F6EF7';

  bool get _isEditing => widget.category != null;

  static const List<String> _generalEmojis = [
    '🛒',
    '🥤',
    '🍟',
    '🧴',
    '🍚',
    '🌾',
    '🧂',
    '🍫',
    '🥩',
    '🧅',
    '🍋',
    '🥚',
    '🧈',
    '🍞',
    '🧀',
    '💊',
    '🔧',
    '👕',
    '📱',
    '🎮',
    '🏠',
    '🚗',
    '📚',
    '🎵',
    '⚽',
    '🌿',
    '🐾',
    '🧸',
    '💄',
    '🪴',
  ];

  final _colors = [
    '#4F6EF7',
    '#00C896',
    '#FF8C42',
    '#9B59B6',
    '#FF4D6A',
    '#FFB020',
    '#00BCD4',
    '#8BC34A',
    '#F06292',
    '#78909C',
    '#FF7043',
    '#26A69A',
  ];

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.category?.name ?? '');
    final profile = Get.find<SettingsController>().profile;
    _emojis = profile.productEmojis.isNotEmpty
        ? profile.productEmojis
        : _generalEmojis;
    _emoji = widget.category?.emoji ?? profile.defaultEmoji;
    _color = widget.category?.color ?? '#4F6EF7';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Color _hexToColor(String hex) {
    final h = hex.replaceFirst('#', '');
    return Color(int.parse('FF$h', radix: 16));
  }

  void _save() {
    if (_nameCtrl.text.trim().isEmpty) {
      Get.snackbar('Required', 'Category name cannot be empty',
          backgroundColor: C.card, colorText: AppColors.red);
      return;
    }
    final cat = CategoryModel(
      id: _isEditing ? widget.category!.id : ctrl.generateId(),
      name: _nameCtrl.text.trim(),
      emoji: _emoji,
      color: _color,
      createdAt: widget.category?.createdAt ?? DateTime.now(),
    );
    if (_isEditing) {
      ctrl.updateCategory(cat);
    } else {
      ctrl.addCategory(cat);
    }
    Get.back();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 420,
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
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: _hexToColor(_color).withOpacity(0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Center(
                  child: Text(_emoji, style: const TextStyle(fontSize: 20))),
            ),
            const SizedBox(width: 10),
            Text(_isEditing ? 'Edit Category' : 'Add Category',
                style: TextStyle(
                    color: C.text,
                    fontSize: 17,
                    fontWeight: FontWeight.w700)),
            const Spacer(),
            GestureDetector(
              onTap: () => Get.back(),
              child: Icon(Icons.close_rounded,
                  color: C.textSub),
            ),
          ]),
        ),
        Divider(color: C.cardBorder, height: 1),

        Padding(
          padding: const EdgeInsets.all(20),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            // Name
            _label('Category Name *'),
            const SizedBox(height: 6),
            TextField(
              controller: _nameCtrl,
              style:
                  TextStyle(color: C.text, fontSize: 13),
              decoration: _inputDec('e.g. Groceries'),
            ),
            const SizedBox(height: 18),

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
                  final isSel = _emoji == e;
                  return GestureDetector(
                    onTap: () => setState(() => _emoji = e),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: isSel
                            ? AppColors.primary.withOpacity(0.15)
                            : C.bg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                            color: isSel
                                ? AppColors.primary
                                : C.cardBorder,
                            width: isSel ? 1.5 : 1),
                      ),
                      child: Center(
                          child: Text(e, style: const TextStyle(fontSize: 22))),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 18),

            // Color
            _label('Color'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _colors.map((hex) {
                final isSel = _color == hex;
                final c = _hexToColor(hex);
                return GestureDetector(
                  onTap: () => setState(() => _color = hex),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: c,
                      shape: BoxShape.circle,
                      border: isSel
                          ? Border.all(color: Colors.white, width: 2.5)
                          : null,
                      boxShadow: isSel
                          ? [
                              BoxShadow(
                                  color: c.withOpacity(0.6), blurRadius: 8)
                            ]
                          : null,
                    ),
                    child: isSel
                        ? const Icon(Icons.check_rounded,
                            color: Colors.white, size: 16)
                        : null,
                  ),
                );
              }).toList(),
            ),
          ]),
        ),

        // Footer
        Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          decoration: BoxDecoration(
              border: Border(top: BorderSide(color: C.cardBorder))),
          child: Row(children: [
            if (_isEditing) ...[
              GestureDetector(
                onTap: () {
                  ctrl.deleteCategory(widget.category!.id);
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
                        color: AppColors.red, size: 15),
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
                      borderRadius: BorderRadius.circular(10)),
                  child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.check_rounded,
                            color: Colors.white, size: 16),
                        const SizedBox(width: 6),
                        Text(_isEditing ? 'Save Changes' : 'Add Category',
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 14)),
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

  InputDecoration _inputDec(String hint) => InputDecoration(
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
            borderSide: const BorderSide(color: AppColors.primary, width: 1.5)),
      );
}
