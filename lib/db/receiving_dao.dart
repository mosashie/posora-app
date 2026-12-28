// lib/db/receiving_dao.dart
//
// Bulk stock receiving. Everything that changes stock happens inside ONE
// database transaction: if anything fails, nothing is saved.
//
//   plan()    — merge the typed lines into variants and see which already exist
//   receive() — create / update products, add stock, write the receipt,
//               stock movements and (optionally) the supplier's bill
//   receipts / reprint helpers

import 'package:posora/db/database_helper.dart';
import 'package:posora/src/models/app_models.dart';
import 'package:posora/src/models/receiving_models.dart';
import 'package:posora/src/utils/article_barcode.dart';
import 'barcode_dao.dart';
import 'package:posora/utils/utils.dart';
import 'package:sqflite/sqflite.dart';

class ReceivingDao {
  ReceivingDao._();
  static final ReceivingDao instance = ReceivingDao._();

  Future<Database> get _db => DatabaseHelper.instance.database;

  // ── Merge lines into variants ─────────────────────────────────────────────
  // The same article + colour + size typed in two cartons becomes ONE variant
  // with the quantities added up.

  static List<VariantPlan> aggregate(List<ReceiveLine> lines) {
    final map = <String, VariantPlan>{};
    for (final l in lines) {
      if (l.qty <= 0) continue;
      final cur = map[l.key];
      if (cur == null) {
        map[l.key] = VariantPlan(
          key: l.key,
          articleNo: l.articleNo.trim(),
          name: l.name.trim(),
          brand: l.brand.trim(),
          categoryId: l.categoryId,
          gender: l.gender,
          color: l.color.trim(),
          size: l.size.trim(),
          qty: l.qty,
          cost: l.cost,
          price: l.price,
        );
      } else {
        final total = cur.qty + l.qty;
        cur.cost = (cur.cost * cur.qty + l.cost * l.qty) / total;
        cur.qty = total;
        if (l.price > 0) cur.price = l.price;
        if (cur.name.isEmpty) cur.name = l.name.trim();
        if (cur.brand.isEmpty) cur.brand = l.brand.trim();
      }
    }
    return map.values.toList();
  }

  // ── Existing products for those variants ──────────────────────────────────

  Future<Map<String, ProductModel>> _existingByKey(
      DatabaseExecutor db, List<VariantPlan> plans) async {
    final arts = plans.map((p) => p.articleNo.toLowerCase()).toSet().toList();
    if (arts.isEmpty) return {};
    final out = <String, ProductModel>{};
    // chunked so a huge receipt never hits SQLite's variable limit
    for (var i = 0; i < arts.length; i += 200) {
      final chunk = arts.sublist(i, i + 200 > arts.length ? arts.length : i + 200);
      final rows = await db.rawQuery(
          'SELECT * FROM products WHERE LOWER(TRIM(article)) IN '
          '(${List.filled(chunk.length, '?').join(',')})',
          chunk);
      for (final r in rows) {
        final p = ProductModel.fromMap(r);
        out.putIfAbsent(variantKey(p.article, p.color, p.size), () => p);
      }
    }
    return out;
  }

  Future<Set<String>> _usedColumn(DatabaseExecutor db, String col) async {
    final rows =
        await db.rawQuery("SELECT $col AS v FROM products WHERE $col != ''");
    return rows.map((r) => r['v'] as String).toSet();
  }

  Future<void> _attachExisting(
      DatabaseExecutor db, List<VariantPlan> plans) async {
    final existing = await _existingByKey(db, plans);
    final usedSkus = await _usedColumn(db, 'sku');
    for (final p in plans) {
      final e = existing[p.key];
      if (e != null) {
        p.existingProductId = e.id;
        p.existingStock = e.stock;
        p.existingPrice = e.price;
        p.existingCost = e.costPrice;
        p.existingBarcode = e.barcode;
        p.sku = e.sku.isNotEmpty ? e.sku : _uniqueSku(p, usedSkus);
      } else {
        p.sku = _uniqueSku(p, usedSkus);
      }
    }
  }

  String _uniqueSku(VariantPlan p, Set<String> used) {
    final base = makeSku(p.articleNo, p.color, p.size);
    var sku = base;
    var n = 2;
    while (used.contains(sku)) {
      sku = '$base-$n';
      n++;
    }
    used.add(sku);
    return sku;
  }

  /// Dry run for the review step. Writes nothing.
  Future<List<VariantPlan>> plan(List<ReceiveLine> lines) async {
    final db = await _db;
    final plans = aggregate(lines);
    await _attachExisting(db, plans);
    plans.sort((a, b) {
      final c = a.articleNo.toLowerCase().compareTo(b.articleNo.toLowerCase());
      if (c != 0) return c;
      final k = a.color.toLowerCase().compareTo(b.color.toLowerCase());
      return k != 0 ? k : compareSizes(a.size, b.size);
    });
    return plans;
  }

  // ── Save ──────────────────────────────────────────────────────────────────

  Future<ReceiveResult> receive(ReceiveRequest req) async {
    final db = await _db;
    final plans = aggregate(req.lines);
    if (plans.isEmpty) {
      throw ReceiveException('Nothing to receive — enter at least one quantity.');
    }

    late ReceiveResult result;
    var colourChanged = false;

    await db.transaction((txn) async {
      await _attachExisting(txn, plans);

      // Barcodes AND old alternate barcodes both count as used.
      final usedBarcodes = await BarcodeDao.instance.usedBarcodes(txn);
      final customColours = await BarcodeDao.instance.customColours(txn);
      final articleCodes = await BarcodeDao.instance.articleCodeMap(txn);
      final usedArticleCodes = await BarcodeDao.instance.usedArticleCodes(txn);

      /// One 8-digit code per article (same for every colour and size).
      String articleCodeOf(VariantPlan p) {
        final k = p.articleNo.trim().toLowerCase();
        return articleCodes.putIfAbsent(k, () {
          final c = ArticleBarcode.newArticleCode(usedArticleCodes);
          usedArticleCodes.add(c);
          return c;
        });
      }

      // A manufacturer barcode typed in the review step is kept as an
      // alternate barcode, so scanning it still finds the product.
      final typedAlias = <String, String>{}; // variant key → typed barcode
      final now = DateTime.now();
      final nowIso = now.toIso8601String();
      final receiptId = newId();
      final receiptNo = await _nextReceiptNo(txn);

      String pickBarcode(VariantPlan p) {
        final typed = (req.barcodeOverrides[p.key] ?? '').trim();
        if (typed.isNotEmpty) {
          if (usedBarcodes.contains(typed)) {
            throw ReceiveException(
                'Barcode $typed is already used by another product '
                '(${p.articleNo} ${p.color} ${p.size}).');
          }
          usedBarcodes.add(typed);
          typedAlias[p.key] = typed;
        }
        // New format:  12341234-GY-31
        final base = ArticleBarcode.build(
            articleCodeOf(p), p.color, p.size, customColours);
        final code = ArticleBarcode.unique(base, usedBarcodes);
        usedBarcodes.add(code);
        return code;
      }

      // Colours typed here join the shop's colour list automatically.
      colourChanged = await BarcodeDao.instance
          .rememberColours(txn, plans.map((p) => p.color));

      final saved = <String, ProductModel>{}; // key → product after save
      var newCount = 0, updatedCount = 0;

      for (final p in plans) {
        final before = p.existingStock;
        ProductModel product;

        if (p.existingProductId != null) {
          final rows = await txn.query('products',
              where: 'id = ?', whereArgs: [p.existingProductId], limit: 1);
          final old = ProductModel.fromMap(rows.first);
          product = old.copyWith(
            stock: old.stock + p.qty,
            costPrice: p.cost > 0 ? p.cost : old.costPrice,
            price: p.price > 0 ? p.price : old.price,
            barcode: old.barcode.isEmpty ? pickBarcode(p) : old.barcode,
            articleCode:
                old.articleCode.isEmpty ? articleCodeOf(p) : old.articleCode,
            brand: old.brand.isEmpty ? p.brand : old.brand,
            gender: old.gender.isEmpty ? p.gender : old.gender,
            sku: old.sku.isEmpty ? p.sku : old.sku,
            isActive: true,
          );
          await txn.update('products', product.toMap(),
              where: 'id = ?', whereArgs: [old.id]);
          updatedCount++;
        } else {
          final base = p.name.isEmpty ? p.articleNo : p.name;
          product = ProductModel(
            id: newId(),
            name: composeVariantName(base, p.color, p.size),
            categoryId: p.categoryId,
            price: p.price,
            costPrice: p.cost,
            stock: p.qty.toDouble(),
            lowStockAlert: 2,
            emoji: '👟',
            isActive: true,
            barcode: pickBarcode(p),
            unit: 'pcs',
            createdAt: now,
            updatedAt: now,
            article: p.articleNo,
            color: p.color,
            size: p.size,
            brand: p.brand,
            gender: p.gender,
            sku: p.sku,
            articleCode: articleCodeOf(p),
          );
          await txn.insert('products', product.toMap(),
              conflictAlgorithm: ConflictAlgorithm.abort);
          newCount++;
        }
        saved[p.key] = product;
        final alias = typedAlias[p.key];
        if (alias != null) {
          await BarcodeDao.instance.addAlias(txn, alias, product.id);
        }

        await txn.insert('stock_movements', {
          'id': newId(),
          'product_id': product.id,
          'type': 'receive',
          'qty_change': p.qty.toDouble(),
          'qty_before': before,
          'qty_after': product.stock,
          'ref_type': 'receipt',
          'ref_id': receiptId,
          'note': 'Stock receipt $receiptNo',
          'created_at': nowIso,
        });
      }

      // Receipt lines — one per carton line, so the carton breakdown is kept.
      var totalPairs = 0;
      var totalAmount = 0.0;
      for (final l in req.lines) {
        if (l.qty <= 0) continue;
        final prod = saved[l.key]!;
        totalPairs += l.qty;
        totalAmount += l.qty * l.cost;
        await txn.insert('stock_receipt_items', {
          'id': newId(),
          'receipt_id': receiptId,
          'carton_no': l.cartonNo,
          'product_id': prod.id,
          'article': l.articleNo,
          'brand': l.brand,
          'name': prod.name,
          'color': l.color,
          'size': l.size,
          'qty': l.qty,
          'cost_price': l.cost,
          'sale_price': l.price,
          'barcode': prod.barcode,
          'sku': prod.sku,
        });
      }

      await txn.insert('stock_receipts', {
        'id': receiptId,
        'receipt_no': receiptNo,
        'supplier_id': req.supplierId,
        'supplier_name': req.supplierName,
        'invoice_no': req.invoiceNo,
        'receive_date': req.receiveDate.toIso8601String(),
        'cartons': req.cartons,
        'warehouse': req.warehouse,
        'notes': req.notes,
        'total_pairs': totalPairs,
        'total_variants': plans.length,
        'total_amount': totalAmount,
        'created_at': nowIso,
      });

      // Optional: record the purchase as a bill from the supplier.
      if (req.addToSupplierBalance &&
          req.supplierId != null &&
          totalAmount > 0) {
        await txn.insert('supplier_payments', {
          'id': newId(),
          'supplier_id': req.supplierId,
          'amount': totalAmount,
          'type': 'bill',
          'payment_method': '',
          'reference': req.invoiceNo.isNotEmpty ? req.invoiceNo : receiptNo,
          'note': 'Stock receipt $receiptNo',
          'created_at': nowIso,
        });
        await txn.rawUpdate('''
          UPDATE suppliers
          SET balance = balance + ?, total_billed = total_billed + ?, updated_at = ?
          WHERE id = ?
        ''', [totalAmount, totalAmount, nowIso, req.supplierId]);
      }

      result = ReceiveResult(
        receiptId: receiptId,
        receiptNo: receiptNo,
        variants: [
          for (final p in plans) ReceivedVariant(saved[p.key]!, p.qty),
        ],
        newProducts: newCount,
        updatedProducts: updatedCount,
        totalPairs: totalPairs,
        totalAmount: totalAmount,
      );
    });

    if (colourChanged) DatabaseHelper.instance.notifyChange('app_kv');
    DatabaseHelper.instance.notifyChange('products');
    DatabaseHelper.instance.notifyChange('stock_receipts');
    if (req.addToSupplierBalance) {
      DatabaseHelper.instance.notifyChange('suppliers');
    }
    return result;
  }

  Future<String> _nextReceiptNo(DatabaseExecutor db) async {
    final rows = await db.rawQuery('SELECT COUNT(*) AS c FROM stock_receipts');
    var n = ((rows.first['c'] as num?) ?? 0).toInt() + 1;
    while (true) {
      final no = 'RCV-${n.toString().padLeft(4, '0')}';
      final hit = await db.query('stock_receipts',
          where: 'receipt_no = ?', whereArgs: [no], limit: 1);
      if (hit.isEmpty) return no;
      n++;
    }
  }

  // ── History / reprint ─────────────────────────────────────────────────────

  Future<List<ReceiptSummary>> listReceipts({int limit = 100}) async {
    final db = await _db;
    final rows = await db.query('stock_receipts',
        orderBy: 'created_at DESC', limit: limit);
    return rows
        .map((r) => ReceiptSummary(
              id: r['id'] as String,
              receiptNo: r['receipt_no'] as String,
              supplierName: (r['supplier_name'] as String?) ?? '',
              invoiceNo: (r['invoice_no'] as String?) ?? '',
              receiveDate: DateTime.tryParse(r['receive_date'] as String) ??
                  DateTime.now(),
              cartons: (r['cartons'] as num).toInt(),
              pairs: (r['total_pairs'] as num).toInt(),
              variants: (r['total_variants'] as num).toInt(),
              amount: (r['total_amount'] as num).toDouble(),
            ))
        .toList();
  }

  /// The variants of a past receipt with the quantity received then.
  /// Uses the product's CURRENT barcode, so a reprint never creates a new one.
  Future<List<ReceivedVariant>> receiptVariants(String receiptId) async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT p.*, SUM(i.qty) AS rcv_qty
      FROM stock_receipt_items i
      JOIN products p ON p.id = i.product_id
      WHERE i.receipt_id = ?
      GROUP BY p.id
    ''', [receiptId]);
    final list = rows
        .map((r) => ReceivedVariant(
            ProductModel.fromMap(r), (r['rcv_qty'] as num).toInt()))
        .toList();
    list.sort((a, b) {
      final c = a.product.article
          .toLowerCase()
          .compareTo(b.product.article.toLowerCase());
      if (c != 0) return c;
      final k =
          a.product.color.toLowerCase().compareTo(b.product.color.toLowerCase());
      return k != 0 ? k : compareSizes(a.product.size, b.product.size);
    });
    return list;
  }
}
