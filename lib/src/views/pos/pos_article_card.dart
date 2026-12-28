// lib/src/views/pos/pos_article_card.dart
//
// The card the POS shows after a scan: the article that was just scanned,
// with its price (and the price code beside it) and a colour × size grid of
// how many are LEFT (shelf stock minus what is already in this cart).
//
//  • the scanned size is outlined
//  • a number badge on a cell = how many of it are in the cart
//  • tap a cell = add that colour/size to the cart (price box takes focus)

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:posora/src/controllers/pos_controller.dart';
import 'package:posora/src/models/app_models.dart';
import 'package:posora/src/models/receiving_models.dart';
import 'package:posora/src/services/price_code_service.dart';
import 'package:posora/src/theme/ai_app_theme.dart';

/// The scan view: one big card per article, newest on top.
class PosArticleCard extends StatelessWidget {
  const PosArticleCard({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<PosController>();
    return Obx(() {
      final cards = ctrl.articleCards.toList();
      if (cards.isEmpty) return PosArticleCard._empty();
      return ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        itemCount: cards.length,
        itemBuilder: (_, i) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: _ArticleBigCard(
              key: ValueKey(cards[i].key), data: cards[i], newest: i == 0),
        ),
      );
    });
  }

  static Widget _empty() => Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.qr_code_scanner_rounded, size: 46, color: C.textMuted),
        const SizedBox(height: 12),
        Text('Scan a product to add it to the cart',
            style: TextStyle(
                color: C.textSub, fontSize: 14, fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        Text('Each article gets its own card with sizes and colours',
            style: TextStyle(color: C.textMuted, fontSize: 12)),
      ]));
}

class _ArticleBigCard extends StatelessWidget {
  final ArticleCardData data;
  final bool newest;
  const _ArticleBigCard({super.key, required this.data, required this.newest});

  static const double _nameW = 120;
  static const double _cellW = 58;
  static const double _totW = 64;

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<PosController>();

    return Obx(() {
      // ignore: unnecessary_statements
      ctrl.articleCards.length; // rebuild when cards change
      final p = data.scanned;
      final variants = List<ProductModel>.from(data.variants);
      final cartLines = ctrl.cart.toList();
      final line = cartLines.firstWhereOrNull((c) => c.product.id == p.id);
      final price = line?.effectivePrice ?? p.price;
      final code = PriceCodeService.instance.encode(p.costPrice);

      double inCart(ProductModel v) => cartLines
          .where((c) => c.product.id == v.id)
          .fold<double>(0, (s, c) => s + c.quantity);
      double left(ProductModel v) {
        final l = v.stock - inCart(v);
        return l < 0 ? 0 : l;
      }

      final hasGrid = variants.length > 1 ||
          p.color.trim().isNotEmpty ||
          p.size.trim().isNotEmpty;

      final colourNames = <String, String>{};
      for (final v in variants) {
        colourNames.putIfAbsent(
            v.color.trim().toLowerCase(), () => v.color.trim());
      }
      final colourKeys = colourNames.keys.toList()..sort();
      final sizes = <String>{for (final v in variants) v.size.trim()}.toList()
        ..sort(compareSizes);
      final totalLeft = variants.fold<double>(0, (s, v) => s + left(v));

      return Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: C.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                  color: AppColors.primary.withOpacity(newest ? 0.7 : 0.25),
                  width: newest ? 1.8 : 1),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              // ── header ────────────────────────────────────────────────
              Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                Text(p.emoji, style: const TextStyle(fontSize: 34)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: C.text,
                                fontSize: 17,
                                fontWeight: FontWeight.w800)),
                        const SizedBox(height: 3),
                        Text(
                          [
                            if (p.article.trim().isNotEmpty)
                              'Article ${p.article.trim()}',
                            if (p.brand.trim().isNotEmpty) p.brand.trim(),
                          ].join('  ·  '),
                          style: TextStyle(color: C.textSub, fontSize: 12.5),
                        ),
                      ]),
                ),
                const SizedBox(width: 12),
                // price + price code beside it
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text('Rs ${price.toStringAsFixed(0)}',
                      style: const TextStyle(
                          color: AppColors.green,
                          fontSize: 24,
                          fontWeight: FontWeight.w900)),
                  if (code.isNotEmpty)
                    Container(
                      margin: const EdgeInsets.only(top: 4),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.orange.withOpacity(0.14),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(code,
                          style: const TextStyle(
                              color: AppColors.orange,
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.2)),
                    ),
                ]),
              ]),
              const SizedBox(height: 12),
              // ── facts ─────────────────────────────────────────────────
              Wrap(spacing: 8, runSpacing: 8, children: [
                if (hasGrid) ...[
                  _chip('${colourKeys.length} colour${colourKeys.length == 1 ? '' : 's'}'),
                  _chip('${sizes.length} size${sizes.length == 1 ? '' : 's'}'),
                ],
                _chip('${fmtQty(totalLeft)} left in this article',
                    color: totalLeft <= 0 ? AppColors.red : AppColors.green),
                if (p.color.trim().isNotEmpty || p.size.trim().isNotEmpty)
                  _chip(
                      'Scanned: ${[
                        p.color.trim(),
                        p.size.trim()
                      ].where((e) => e.isNotEmpty).join(' / ')}',
                      color: AppColors.primary),
              ]),
              if (hasGrid) ...[
                const SizedBox(height: 14),
                Row(children: [
                  Text('Left by colour and size',
                      style: TextStyle(
                          color: C.text,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800)),
                  const Spacer(),
                  Text('tap a size to add it',
                      style: TextStyle(color: C.textMuted, fontSize: 11.5)),
                ]),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          _head('Colour  \\  Size', _nameW, left: true),
                          for (final s in sizes)
                            _head(s.isEmpty ? '—' : s, _cellW),
                          _head('Total', _totW),
                        ]),
                        for (final ck in colourKeys)
                          Container(
                            decoration: BoxDecoration(
                                border: Border(
                                    top: BorderSide(color: C.cardBorder))),
                            child: Row(children: [
                              SizedBox(
                                  width: _nameW,
                                  child: Text(
                                      colourNames[ck]!.isEmpty
                                          ? '—'
                                          : colourNames[ck]!,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          color: C.text,
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w800))),
                              for (final s in sizes)
                                _cell(
                                  ctrl,
                                  p,
                                  variants
                                      .where((v) =>
                                          v.color.trim().toLowerCase() == ck &&
                                          v.size.trim() == s)
                                      .toList(),
                                  left,
                                  inCart,
                                ),
                              SizedBox(
                                  width: _totW,
                                  child: Text(
                                      fmtQty(variants
                                          .where((v) =>
                                              v.color.trim().toLowerCase() ==
                                              ck)
                                          .fold<double>(
                                              0, (a, v) => a + left(v))),
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                          color: C.text,
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w800))),
                            ]),
                          ),
                        Container(
                          margin: const EdgeInsets.only(top: 4),
                          padding: const EdgeInsets.only(top: 6),
                          decoration: BoxDecoration(
                              border: Border(
                                  top: BorderSide(
                                      color: C.textMuted, width: 1.2))),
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
                                  child: Text(
                                      fmtQty(variants
                                          .where((v) => v.size.trim() == s)
                                          .fold<double>(
                                              0, (a, v) => a + left(v))),
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                          color: C.textSub,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w800))),
                            SizedBox(
                                width: _totW,
                                child: Text(fmtQty(totalLeft),
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                        color: AppColors.primary,
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w900))),
                          ]),
                        ),
                      ]),
                ),
              ],
            ]),
          ),
        ],
      );
    });
  }

  Widget _chip(String t, {Color? color}) {
    final c = color ?? C.textSub;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
          color: c.withOpacity(0.12),
          borderRadius: BorderRadius.circular(8)),
      child: Text(t,
          style:
              TextStyle(color: c, fontSize: 12, fontWeight: FontWeight.w700)),
    );
  }

  Widget _head(String t, double w, {bool left = false}) => SizedBox(
      width: w,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(t,
            textAlign: left ? TextAlign.left : TextAlign.center,
            style: TextStyle(
                color: C.textSub, fontSize: 11.5, fontWeight: FontWeight.w800)),
      ));

  Widget _cell(
    PosController ctrl,
    ProductModel scanned,
    List<ProductModel> items,
    double Function(ProductModel) left,
    double Function(ProductModel) inCart,
  ) {
    if (items.isEmpty) {
      return SizedBox(
          width: _cellW,
          height: 40,
          child: Center(
              child: Text('–',
                  style: TextStyle(color: C.textMuted, fontSize: 13))));
    }
    final first = items.first;
    final qty = items.fold<double>(0, (s, v) => s + left(v));
    final inC = items.fold<double>(0, (s, v) => s + inCart(v));
    final col = qty <= 0
        ? AppColors.red
        : (qty <= first.lowStockAlert ? AppColors.orange : AppColors.green);
    final isScanned = items.any((v) => v.id == scanned.id);
    return GestureDetector(
      onTap: qty <= 0
          ? null
          : () {
              final v = items.firstWhere((x) => left(x) > 0, orElse: () => first);
              if (ctrl.addToCart(v)) ctrl.focusPrice(v.id);
            },
      child: Container(
        width: _cellW - 6,
        height: 36,
        margin: const EdgeInsets.fromLTRB(3, 2, 3, 2),
        decoration: BoxDecoration(
          color: col.withOpacity(0.13),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
              color: isScanned ? AppColors.primary : Colors.transparent,
              width: isScanned ? 2.2 : 1),
        ),
        child: Stack(children: [
          Center(
              child: Text(fmtQty(qty),
                  style: TextStyle(
                      color: col, fontSize: 14, fontWeight: FontWeight.w800))),
          if (inC > 0)
            Positioned(
              top: 1,
              right: 3,
              child: Text('🛒${fmtQty(inC)}',
                  style: const TextStyle(
                      fontSize: 8.5,
                      color: AppColors.primary,
                      fontWeight: FontWeight.w900)),
            ),
        ]),
      ),
    );
  }
}
