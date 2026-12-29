// lib/src/views/pos/pos_article_card.dart
//
// The card the POS shows after a scan: the article that was just scanned,
// with its price (and the price code beside it) and a colour × size grid of
// how many are LEFT (shelf stock minus what is already in this cart).
//
//  • the scanned size is filled blue
//  • a small blue badge on a size = how many of it are in the cart
//  • the card is for looking only: tapping it does NOT add to the cart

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

  static const double _nameW = 110;
  static const double _cellW = 54;
  static const double _totW = 60;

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
      final showColour = colourKeys.length > 1 || colourKeys.first.isNotEmpty;
      final showTotal = sizes.length > 1;

      final details = [
        if (p.article.trim().isNotEmpty) 'Article ${p.article.trim()}',
        if (p.brand.trim().isNotEmpty) p.brand.trim(),
      ].join('  ·  ');
      final picked = [p.color.trim(), p.size.trim()]
          .where((e) => e.isNotEmpty)
          .join(' / ');

      return Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
              color: newest ? AppColors.primary : C.cardBorder,
              width: newest ? 1.5 : 1),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // ── name + price ──────────────────────────────────────────────
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: C.text,
                            fontSize: 18,
                            fontWeight: FontWeight.w700)),
                    if (details.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(details,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: C.textSub, fontSize: 12.5)),
                    ],
                  ]),
            ),
            const SizedBox(width: 12),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('Rs ${price.toStringAsFixed(0)}',
                  style: TextStyle(
                      color: C.text,
                      fontSize: 24,
                      fontWeight: FontWeight.w800)),
              if (code.isNotEmpty)
                Text(code,
                    style: const TextStyle(
                        color: AppColors.orange,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2)),
            ]),
          ]),
          const SizedBox(height: 10),
          // ── the scanned one and how many are left of it ───────────────
          Row(children: [
            if (picked.isNotEmpty) ...[
              Flexible(
                child: Text(picked,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: AppColors.primary,
                        fontSize: 14,
                        fontWeight: FontWeight.w700)),
              ),
              Text('   ·   ',
                  style: TextStyle(color: C.textMuted, fontSize: 14)),
            ],
            Text('${fmtQty(left(p))} ${p.unit} left',
                style: TextStyle(
                    color: _stockColor(left(p), p.lowStockAlert),
                    fontSize: 14,
                    fontWeight: FontWeight.w700)),
          ]),
          // ── left by colour and size ───────────────────────────────────
          if (hasGrid) ...[
            const SizedBox(height: 14),
            Divider(height: 1, color: C.cardBorder),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      if (showColour) _head('', _nameW),
                      for (final s in sizes)
                        _head(s.isEmpty ? 'Left' : s, _cellW),
                      if (showTotal) _head('Total', _totW),
                    ]),
                    for (final ck in colourKeys)
                      Row(children: [
                        if (showColour)
                          SizedBox(
                              width: _nameW,
                              child: Text(
                                  colourNames[ck]!.isEmpty
                                      ? '—'
                                      : colourNames[ck]!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      color: C.text,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600))),
                        for (final s in sizes)
                          _cell(
                            p,
                            variants
                                .where((v) =>
                                    v.color.trim().toLowerCase() == ck &&
                                    v.size.trim() == s)
                                .toList(),
                            left,
                            inCart,
                          ),
                        if (showTotal)
                          SizedBox(
                              width: _totW,
                              child: Text(
                                  fmtQty(variants
                                      .where((v) =>
                                          v.color.trim().toLowerCase() == ck)
                                      .fold<double>(0, (a, v) => a + left(v))),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                      color: C.textSub,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700))),
                      ]),
                  ]),
            ),
          ],
        ]),
      );
    });
  }

  /// Red = finished, orange = low, normal text = fine.
  static Color _stockColor(double qty, num low) => qty <= 0
      ? AppColors.red
      : (qty <= low ? AppColors.orange : C.text);

  Widget _head(String t, double w) => SizedBox(
      width: w,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(t,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                color: C.textSub, fontSize: 12, fontWeight: FontWeight.w600)),
      ));

  /// One size: how many are left. Display only, no tap.
  Widget _cell(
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
    final qty = items.fold<double>(0, (s, v) => s + left(v));
    final inC = items.fold<double>(0, (s, v) => s + inCart(v));
    final isScanned = items.any((v) => v.id == scanned.id);
    return SizedBox(
      width: _cellW,
      height: 40,
      child: Stack(children: [
        Container(
          margin: const EdgeInsets.all(3),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isScanned ? AppColors.primary : C.bg,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(fmtQty(qty),
              style: TextStyle(
                  color: isScanned
                      ? Colors.white
                      : _stockColor(qty, items.first.lowStockAlert),
                  fontSize: 14,
                  fontWeight: FontWeight.w700)),
        ),
        if (inC > 0)
          Positioned(
            top: 0,
            right: 0,
            child: Container(
              constraints: const BoxConstraints(minWidth: 16),
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: C.card, width: 1.2),
              ),
              child: Text(fmtQty(inC),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 9,
                      fontWeight: FontWeight.w800)),
            ),
          ),
      ]),
    );
  }
}
