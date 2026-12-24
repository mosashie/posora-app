// lib/src/models/receiving_models.dart
//
// Models for the Bulk Stock Receiving screen (shoe / clothes shops):
//   • Draft*  — what the shopkeeper is typing (mutable, lives in the controller)
//   • ReceiveLine / ReceiveRequest — what gets saved
//   • VariantPlan — one size+colour of one article after merging all cartons
//   • ReceiveResult / ReceivedVariant / ReceiptSummary — what comes back

import 'package:posora/src/models/app_models.dart';
import 'package:posora/utils/utils.dart';

// ─── Helpers ─────────────────────────────────────────────────────────────────

/// One size / colour of one article. Case and spaces do not matter, so
/// "Brown" and " brown " are the same variant.
String variantKey(String article, String color, String size) =>
    '${article.trim().toLowerCase()}|${color.trim().toLowerCase()}|${size.trim().toLowerCase()}';

/// "Clarks Kids - BROWN - 5" — the product name POS, receipts and search show.
String composeVariantName(String base, String color, String size) {
  final parts = <String>[base.trim()];
  if (color.trim().isNotEmpty) parts.add(color.trim());
  if (size.trim().isNotEmpty) parts.add(size.trim());
  return parts.join(' - ');
}

/// Sorts sizes the way a shopkeeper expects: 7, 8, 9, 10 (not 10, 7, 8, 9).
int compareSizes(String a, String b) {
  final na = double.tryParse(a), nb = double.tryParse(b);
  if (na != null && nb != null) return na.compareTo(nb);
  if (na != null) return -1;
  if (nb != null) return 1;
  return a.toLowerCase().compareTo(b.toLowerCase());
}

/// "3-8" → [3..8], "6,7,8" → [6,7,8], "S M L" → [S,M,L]. Duplicates removed.
List<String> parseSizeList(String raw) {
  final out = <String>[];
  for (final t in raw.split(RegExp(r'[,\s]+'))) {
    if (t.isEmpty) continue;
    final m = RegExp(r'^(\d+)-(\d+)$').firstMatch(t);
    if (m != null) {
      final a = int.parse(m.group(1)!), b = int.parse(m.group(2)!);
      if (b >= a && b - a <= 60) {
        for (var i = a; i <= b; i++) {
          out.add('$i');
        }
        continue;
      }
    }
    out.add(t);
  }
  final seen = <String>{};
  return out.where((s) => seen.add(s.toLowerCase())).take(60).toList();
}

/// Short SKU such as "92547467-BRO-42".
String makeSku(String article, String color, String size) {
  String clean(String s) =>
      s.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
  final c = clean(color);
  final col = c.isEmpty ? 'NA' : (c.length > 3 ? c.substring(0, 3) : c);
  final art = clean(article);
  final sz = clean(size);
  return [if (art.isNotEmpty) art, col, if (sz.isNotEmpty) sz].join('-');
}

// ─── Draft (what the user is typing) ─────────────────────────────────────────

class DraftColour {
  final String id = newId();
  String name = '';

  /// size label → quantity
  final Map<String, int> qty = {};
}

class DraftArticle {
  final String id = newId();
  String articleNo = '';
  String name = '';
  String brand = '';
  String categoryId = '';
  String gender = 'Men';
  double cost = 0;
  double price = 0;
  List<String> sizes = [];
  final List<DraftColour> colours = [];

  int get totalQty {
    var t = 0;
    for (final c in colours) {
      for (final s in sizes) {
        t += c.qty[s] ?? 0;
      }
    }
    return t;
  }

  /// "Clarks Kids" — brand + name, or the article number if both are empty.
  String get baseName {
    final n = '${brand.trim()} ${name.trim()}'.trim();
    return n.isEmpty ? articleNo.trim() : n;
  }
}

class DraftCarton {
  final String id = newId();
  final List<DraftArticle> articles = [];
}

// ─── Save request ────────────────────────────────────────────────────────────

class ReceiveLine {
  final int cartonNo;
  final String articleNo;
  final String name; // brand + name
  final String brand;
  final String categoryId;
  final String gender;
  final String color;
  final String size;
  final int qty;
  final double cost;
  final double price;

  const ReceiveLine({
    required this.cartonNo,
    required this.articleNo,
    required this.name,
    required this.brand,
    required this.categoryId,
    required this.gender,
    required this.color,
    required this.size,
    required this.qty,
    required this.cost,
    required this.price,
  });

  String get key => variantKey(articleNo, color, size);
}

class ReceiveRequest {
  final String? supplierId;
  final String supplierName;
  final String invoiceNo;
  final DateTime receiveDate;
  final int cartons;
  final String warehouse;
  final String notes;
  final bool addToSupplierBalance;
  final List<ReceiveLine> lines;

  /// variant key → manufacturer barcode typed / scanned in the review step.
  /// A variant that is not here gets a generated in-store barcode.
  final Map<String, String> barcodeOverrides;

  const ReceiveRequest({
    this.supplierId,
    this.supplierName = '',
    this.invoiceNo = '',
    required this.receiveDate,
    required this.cartons,
    this.warehouse = '',
    this.notes = '',
    this.addToSupplierBalance = false,
    required this.lines,
    this.barcodeOverrides = const {},
  });
}

// ─── Plan (merged variants) ──────────────────────────────────────────────────

class VariantPlan {
  final String key;
  final String articleNo;
  String name;
  String brand;
  String categoryId;
  String gender;
  final String color;
  final String size;
  int qty;
  double cost; // weighted average if the same variant is in several cartons
  double price;

  // Filled in from the database
  String? existingProductId;
  double existingStock = 0;
  double existingPrice = 0;
  double existingCost = 0;
  String existingBarcode = '';
  String sku = '';

  VariantPlan({
    required this.key,
    required this.articleNo,
    required this.name,
    required this.brand,
    required this.categoryId,
    required this.gender,
    required this.color,
    required this.size,
    required this.qty,
    required this.cost,
    required this.price,
  });

  bool get isNew => existingProductId == null;
  bool get priceChanges =>
      !isNew && price > 0 && (price - existingPrice).abs() > 0.001;
}

// ─── Results ─────────────────────────────────────────────────────────────────

class ReceivedVariant {
  final ProductModel product;
  final int qty; // pairs received on this receipt
  const ReceivedVariant(this.product, this.qty);
}

class ReceiveResult {
  final String receiptId;
  final String receiptNo;
  final List<ReceivedVariant> variants;
  final int newProducts;
  final int updatedProducts;
  final int totalPairs;
  final double totalAmount;
  const ReceiveResult({
    required this.receiptId,
    required this.receiptNo,
    required this.variants,
    required this.newProducts,
    required this.updatedProducts,
    required this.totalPairs,
    required this.totalAmount,
  });
}

class ReceiptSummary {
  final String id;
  final String receiptNo;
  final String supplierName;
  final String invoiceNo;
  final DateTime receiveDate;
  final int cartons;
  final int pairs;
  final int variants;
  final double amount;
  const ReceiptSummary({
    required this.id,
    required this.receiptNo,
    required this.supplierName,
    required this.invoiceNo,
    required this.receiveDate,
    required this.cartons,
    required this.pairs,
    required this.variants,
    required this.amount,
  });
}

/// A problem the user can fix (duplicate barcode, nothing to receive …).
class ReceiveException implements Exception {
  final String message;
  ReceiveException(this.message);
  @override
  String toString() => message;
}
