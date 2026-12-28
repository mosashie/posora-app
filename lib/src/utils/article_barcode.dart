// lib/src/utils/article_barcode.dart
//
// The shoe / clothes barcode format:
//
//        12341234 - GY - 31
//        │          │    └─ size
//        │          └────── colour code (2 letters)
//        └───────────────── article code (8 digits, same for every colour and
//                           size of one article)
//
// Scanning any of them finds that one size + colour; the first part tells
// which article it belongs to, so all its other colours and sizes can be shown.
// Printed as Code 128 (it can hold letters and dashes).

import 'dart:math';

class ArticleBarcode {
  ArticleBarcode._();

  /// Colour name (lower case) → 2-letter code. The shop can add / change its
  /// own in the Barcodes screen; those win over this list.
  static const Map<String, String> defaultColours = {
    'black': 'BK',
    'white': 'WH',
    'off white': 'OW',
    'grey': 'GY',
    'gray': 'GY',
    'dark grey': 'DG',
    'light grey': 'LG',
    'brown': 'BR',
    'dark brown': 'DB',
    'light brown': 'LB',
    'coffee': 'CF',
    'tan': 'TN',
    'camel': 'CM',
    'beige': 'BG',
    'cream': 'CR',
    'skin': 'SK',
    'khaki': 'KH',
    'olive': 'OL',
    'blue': 'BL',
    'navy': 'NV',
    'navy blue': 'NV',
    'sky blue': 'SB',
    'royal blue': 'RB',
    'red': 'RD',
    'maroon': 'MR',
    'mehroon': 'MR',
    'wine': 'WN',
    'pink': 'PK',
    'purple': 'PR',
    'green': 'GN',
    'dark green': 'DN',
    'yellow': 'YL',
    'mustard': 'MS',
    'orange': 'OR',
    'golden': 'GD',
    'gold': 'GD',
    'silver': 'SL',
    'copper': 'CP',
    'bronze': 'BZ',
    'peach': 'PC',
    'turquoise': 'TQ',
    'multi': 'MT',
    'multicolor': 'MT',
    'multi color': 'MT',
  };

  static String _norm(String s) =>
      s.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  /// 2-letter code for [colour]. Order: the shop's own list, the built-in
  /// list, then made from the name (two words → initials, one word → first
  /// two letters). Empty colour → ''.
  static String colourCode(String colour, [Map<String, String>? custom]) {
    final n = _norm(colour);
    if (n.isEmpty) return '';
    final mine = custom?[n];
    if (mine != null && mine.trim().isNotEmpty) return mine.trim().toUpperCase();
    final built = defaultColours[n];
    if (built != null) return built;
    final words = n
        .split(RegExp(r'[^a-z0-9]+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return '';
    if (words.length >= 2) {
      return (words[0][0] + words[1][0]).toUpperCase();
    }
    final w = words.first;
    return (w.length >= 2 ? w.substring(0, 2) : '${w}X').toUpperCase();
  }

  /// "UK 8" → "UK8", "8/9" → "8.9". Only A-Z 0-9 . _ stay.
  static String sizeCode(String size) {
    var s = size.trim().toUpperCase().replaceAll(' ', '').replaceAll('/', '.');
    s = s.replaceAll(RegExp(r'[^A-Z0-9._]'), '');
    return s;
  }

  /// "12341234-GY-31". Empty parts are left out.
  static String build(String articleCode, String colour, String size,
      [Map<String, String>? customColours]) {
    final parts = <String>[
      articleCode.trim(),
      colourCode(colour, customColours),
      sizeCode(size),
    ].where((p) => p.isNotEmpty).toList();
    return parts.join('-');
  }

  /// A new random 8-digit article code that is not in [used].
  static String newArticleCode(Set<String> used, [Random? rng]) {
    final r = rng ?? Random.secure();
    for (var i = 0; i < 1000; i++) {
      final code = (10000000 + r.nextInt(90000000)).toString();
      if (!used.contains(code)) return code;
    }
    throw StateError('Could not make a unique article code');
  }

  /// If a scanned / typed text is "12341234" or starts with "12341234-",
  /// returns the 8-digit article code, otherwise null.
  static String? articleCodeOf(String scanned) {
    final m = RegExp(r'^(\d{8})(?:-|$)').firstMatch(scanned.trim());
    return m?.group(1);
  }

  /// true when [barcode] is already in the new format.
  static bool isNewFormat(String barcode) =>
      RegExp(r'^\d{8}-').hasMatch(barcode.trim());

  /// [base] if free, else base-2, base-3 …
  static String unique(String base, Set<String> used) {
    if (!used.contains(base)) return base;
    var n = 2;
    while (used.contains('$base-$n')) {
      n++;
    }
    return '$base-$n';
  }
}
