// lib/db/barcode_dao.dart
//
// Article codes, alternate barcodes ("aliases") and converting old products
// to the new barcode format  12341234-GY-31.
//
// Everything works on a DatabaseExecutor, so it runs inside a transaction and
// also over the LAN (extra PCs).

import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import 'package:posora/src/models/app_models.dart';
import 'package:posora/src/models/receiving_models.dart' show compareSizes;
import 'package:posora/src/utils/article_barcode.dart';

import 'database_helper.dart';

/// One article as shown on the Barcodes screen.
class ArticleSummary {
  final String article; // as typed, e.g. "A-501"
  final String articleCode; // '' when none yet
  final int variants;
  final int oldFormat; // variants whose barcode is not in the new format
  final double stock;
  const ArticleSummary({
    required this.article,
    required this.articleCode,
    required this.variants,
    required this.oldFormat,
    required this.stock,
  });

  bool get allNew => oldFormat == 0 && articleCode.isNotEmpty;
}

class ConvertResult {
  final int articles;
  final int products;
  final int aliases;
  const ConvertResult(this.articles, this.products, this.aliases);
}

class BarcodeDao {
  BarcodeDao._();
  static final BarcodeDao instance = BarcodeDao._();

  Future<Database> get _db => DatabaseHelper.instance.database;

  // ── Used codes ────────────────────────────────────────────────────────────

  /// Every barcode already in use: product barcodes + aliases.
  Future<Set<String>> usedBarcodes(DatabaseExecutor db) async {
    final a = await db
        .rawQuery("SELECT barcode AS b FROM products WHERE barcode <> ''");
    final b = await db.rawQuery('SELECT barcode AS b FROM barcode_aliases');
    return {
      for (final r in a) r['b'] as String,
      for (final r in b) r['b'] as String,
    };
  }

  Future<Set<String>> _usedArticleCodes(DatabaseExecutor db) async {
    final r = await db.rawQuery(
        "SELECT DISTINCT article_code AS c FROM products WHERE article_code <> ''");
    return {for (final x in r) x['c'] as String};
  }

  /// The shop's own colour codes (app_kv → colour_codes).
  Future<Map<String, String>> customColours(DatabaseExecutor db) async {
    try {
      final r = await db.query('app_kv',
          columns: ['value'],
          where: 'key = ?',
          whereArgs: ['colour_codes'],
          limit: 1);
      if (r.isEmpty) return {};
      final raw = (r.first['value'] as String?) ?? '';
      if (raw.isEmpty) return {};
      final j = jsonDecode(raw) as Map<String, dynamic>;
      return j.map((k, v) => MapEntry(k, v.toString()));
    } catch (_) {
      return {};
    }
  }

  /// Adds colours that are not in the shop's colour list yet (code made from
  /// the name). Returns true when the list changed.
  Future<bool> rememberColours(
      DatabaseExecutor db, Iterable<String> names) async {
    final map = await customColours(db);
    var changed = false;
    for (final n in names) {
      final k = n.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
      if (k.isEmpty || map.containsKey(k)) continue;
      map[k] = ArticleBarcode.colourCode(k);
      changed = true;
    }
    if (changed) {
      await db.insert('app_kv', {'key': 'colour_codes', 'value': jsonEncode(map)},
          conflictAlgorithm: ConflictAlgorithm.replace);
    }
    return changed;
  }

  /// lower-case article text → its article code, for every article that has one.
  Future<Map<String, String>> articleCodeMap(DatabaseExecutor db) async {
    final r = await db.rawQuery(
        "SELECT LOWER(TRIM(article)) AS a, MAX(article_code) AS c FROM products "
        "WHERE article_code <> '' AND TRIM(article) <> '' GROUP BY LOWER(TRIM(article))");
    return {for (final x in r) x['a'] as String: x['c'] as String};
  }

  /// All article codes in use (so new ones never repeat).
  Future<Set<String>> usedArticleCodes(DatabaseExecutor db) =>
      _usedArticleCodes(db);

  // ── Article code ──────────────────────────────────────────────────────────

  /// The article code [p] belongs to:
  ///   1. another product with the same article text already has one → that
  ///   2. the product's own saved code
  ///   3. a new unique one
  /// '' when the product has no article.
  Future<String> ensureArticleCode(DatabaseExecutor db, ProductModel p) async {
    final art = p.article.trim().toLowerCase();
    if (art.isEmpty) return p.articleCode;
    final sib = await db.rawQuery(
        "SELECT article_code AS c FROM products "
        "WHERE LOWER(TRIM(article)) = ? AND article_code <> '' AND id <> ? LIMIT 1",
        [art, p.id]);
    if (sib.isNotEmpty) return sib.first['c'] as String;
    if (p.articleCode.isNotEmpty) return p.articleCode;
    // the barcode already carries the code (12341234-GY-31)
    final fromBarcode = ArticleBarcode.articleCodeOf(p.barcode);
    if (fromBarcode != null && ArticleBarcode.isNewFormat(p.barcode)) {
      return fromBarcode;
    }
    final own = await db.rawQuery(
        "SELECT article_code AS c FROM products WHERE id = ? AND article_code <> ''",
        [p.id]);
    if (own.isNotEmpty) return own.first['c'] as String;
    final used = await _usedArticleCodes(db);
    return ArticleBarcode.newArticleCode(used);
  }

  /// Article code for an article TEXT (used before the product is saved,
  /// e.g. by the product form). Existing one, or a new one.
  Future<String> articleCodeForText(String article) async {
    final db = await _db;
    final art = article.trim().toLowerCase();
    if (art.isEmpty) return '';
    final r = await db.rawQuery(
        "SELECT article_code AS c FROM products "
        "WHERE LOWER(TRIM(article)) = ? AND article_code <> '' LIMIT 1",
        [art]);
    if (r.isNotEmpty) return r.first['c'] as String;
    return ArticleBarcode.newArticleCode(await _usedArticleCodes(db));
  }

  // ── Aliases ───────────────────────────────────────────────────────────────

  Future<void> addAlias(
      DatabaseExecutor db, String barcode, String productId) async {
    final b = barcode.trim();
    if (b.isEmpty) return;
    await db.insert('barcode_aliases', {'barcode': b, 'product_id': productId},
        conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  Future<ProductModel?> findByAlias(DatabaseExecutor db, String code) async {
    final rows = await db.rawQuery(
        'SELECT p.* FROM barcode_aliases a JOIN products p ON p.id = a.product_id '
        'WHERE a.barcode = ? AND p.is_active = 1 LIMIT 1',
        [code]);
    return rows.isEmpty ? null : ProductModel.fromMap(rows.first);
  }

  Future<List<String>> aliasesOf(String productId) async {
    final db = await _db;
    final r = await db.query('barcode_aliases',
        columns: ['barcode'], where: 'product_id = ?', whereArgs: [productId]);
    return r.map((x) => x['barcode'] as String).toList();
  }

  // ── Article lookups ───────────────────────────────────────────────────────

  /// Every colour / size of the article that [code] belongs to
  /// (a scanned barcode, or just the 8-digit article code).
  Future<List<ProductModel>> variantsByCode(String code) async {
    final db = await _db;
    final ac = ArticleBarcode.articleCodeOf(code);
    if (ac == null) return [];
    final rows = await db.query('products',
        where: 'article_code = ?', whereArgs: [ac]);
    final list = rows.map(ProductModel.fromMap).toList();
    list.sort((a, b) {
      final c = a.color.toLowerCase().compareTo(b.color.toLowerCase());
      return c != 0 ? c : compareSizes(a.size, b.size);
    });
    return list;
  }

  /// Other colours / sizes of the same article as [p] (including [p]).
  Future<List<ProductModel>> siblingsOf(ProductModel p) async {
    final db = await _db;
    List<Map<String, Object?>> rows;
    if (p.articleCode.isNotEmpty) {
      rows = await db.query('products',
          where: 'article_code = ?', whereArgs: [p.articleCode]);
    } else if (p.article.trim().isNotEmpty) {
      rows = await db.rawQuery(
          'SELECT * FROM products WHERE LOWER(TRIM(article)) = ?',
          [p.article.trim().toLowerCase()]);
    } else {
      return [p];
    }
    final list = rows.map(ProductModel.fromMap).toList();
    list.sort((a, b) {
      final c = a.color.toLowerCase().compareTo(b.color.toLowerCase());
      return c != 0 ? c : compareSizes(a.size, b.size);
    });
    return list;
  }

  // ── Barcodes screen ───────────────────────────────────────────────────────

  Future<List<ArticleSummary>> articleSummaries() async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT TRIM(article) AS art,
             MAX(article_code) AS code,
             COUNT(*) AS n,
             SUM(CASE WHEN barcode GLOB '[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]-*'
                      THEN 0 ELSE 1 END) AS old_n,
             SUM(stock) AS stock
      FROM products
      WHERE TRIM(article) <> ''
      GROUP BY LOWER(TRIM(article))
      ORDER BY LOWER(TRIM(article))
    ''');
    return rows
        .map((r) => ArticleSummary(
              article: r['art'] as String,
              articleCode: (r['code'] as String?) ?? '',
              variants: (r['n'] as num).toInt(),
              oldFormat: ((r['old_n'] as num?) ?? 0).toInt(),
              stock: ((r['stock'] as num?) ?? 0).toDouble(),
            ))
        .toList();
  }

  /// Number of products without an article (grocery items, etc.).
  Future<int> productsWithoutArticle() async {
    final db = await _db;
    final r = await db.rawQuery(
        "SELECT COUNT(*) AS c FROM products WHERE TRIM(article) = ''");
    return ((r.first['c'] as num?) ?? 0).toInt();
  }

  // ── Convert old → new format ──────────────────────────────────────────────

  /// Gives every product of the chosen articles (all when [articles] is null)
  /// the new barcode. The old barcode stays as an alias, so old stickers
  /// still scan. Nothing is deleted. Returns what was changed.
  Future<ConvertResult> convert({
    List<String>? articles,
    Map<String, String>? customColours,
  }) async {
    final db = await _db;
    final colours = customColours ?? await this.customColours(db);
    final only = articles?.map((a) => a.trim().toLowerCase()).toSet();
    var nArticles = 0, nProducts = 0, nAliases = 0;

    await db.transaction((txn) async {
      final rows = await txn
          .rawQuery("SELECT * FROM products WHERE TRIM(article) <> ''");
      final byArticle = <String, List<ProductModel>>{};
      for (final r in rows) {
        final p = ProductModel.fromMap(r);
        final k = p.article.trim().toLowerCase();
        if (only != null && !only.contains(k)) continue;
        byArticle.putIfAbsent(k, () => []).add(p);
      }

      final used = await usedBarcodes(txn);
      final usedCodes = await _usedArticleCodes(txn);
      final now = DateTime.now().toIso8601String();

      for (final entry in byArticle.entries) {
        final list = entry.value;
        var code = '';
        for (final p in list) {
          if (p.articleCode.isNotEmpty) {
            code = p.articleCode;
            break;
          }
        }
        if (code.isEmpty) {
          code = ArticleBarcode.newArticleCode(usedCodes);
          usedCodes.add(code);
        }
        var touched = false;
        for (final p in list) {
          final base = ArticleBarcode.build(code, p.color, p.size, colours);
          final alreadyNew = ArticleBarcode.isNewFormat(p.barcode) &&
              p.barcode.startsWith('$code-') &&
              p.articleCode == code;
          if (alreadyNew) continue;
          // free our own current barcode so a re-convert can keep it
          if (p.barcode.isNotEmpty) used.remove(p.barcode);
          final fresh = ArticleBarcode.unique(base, used);
          used.add(fresh);
          if (p.barcode.isNotEmpty && p.barcode != fresh) {
            await addAlias(txn, p.barcode, p.id);
            used.add(p.barcode); // an alias is a used code too
            nAliases++;
          }
          await txn.update(
              'products',
              {'barcode': fresh, 'article_code': code, 'updated_at': now},
              where: 'id = ?',
              whereArgs: [p.id]);
          nProducts++;
          touched = true;
        }
        if (touched) nArticles++;
      }
    });

    DatabaseHelper.instance.notifyChange('products');
    return ConvertResult(nArticles, nProducts, nAliases);
  }
}
