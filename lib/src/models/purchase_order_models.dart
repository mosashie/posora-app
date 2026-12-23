// lib/db/purchase_order_dao.dart
//
// All purchase-order DB work lives here. Nothing else is touched.
//
// The important rule: an order does NOT affect product stock or the supplier
// balance until it is RECEIVED. receiveOrder() is the only method that writes
// to `products` or `supplier_payments`, and it does the whole thing in one
// transaction so a half-finished receive can't corrupt your stock.

import 'package:posora/db/purchase_order_dao.dart';
import 'package:sqflite/sqflite.dart';

class PurchaseOrderDao {
  final Database db;
  PurchaseOrderDao(this.db);

  String _now() => DateTime.now().toIso8601String();

  // ═══════════════════════════════════════════════════════════════════════════
  //  Order numbers
  // ═══════════════════════════════════════════════════════════════════════════

  /// PO-1001, PO-1002, ...
  Future<String> nextOrderNo() async {
    final rows = await db.rawQuery(
        "SELECT order_no FROM purchase_orders ORDER BY created_at DESC LIMIT 1");
    if (rows.isEmpty) return 'PO-1001';
    final last = rows.first['order_no'] as String? ?? '';
    final n = int.tryParse(last.replaceAll(RegExp(r'[^0-9]'), '')) ?? 1000;
    return 'PO-${n + 1}';
  }

  // ═══════════════════════════════════════════════════════════════════════════
  //  Reads
  // ═══════════════════════════════════════════════════════════════════════════

  /// All orders, newest first. Optionally filtered by supplier and/or status.
  Future<List<PurchaseOrderModel>> getOrders({
    String? supplierId,
    OrderStatus? status,
    int limit = 300,
  }) async {
    final where = <String>[];
    final args = <Object?>[];
    if (supplierId != null) {
      where.add('supplier_id = ?');
      args.add(supplierId);
    }
    if (status != null) {
      where.add('status = ?');
      args.add(status.value);
    }
    final rows = await db.query(
      'purchase_orders',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: where.isEmpty ? null : args,
      orderBy: 'created_at DESC',
      limit: limit,
    );
    return rows.map(PurchaseOrderModel.fromMap).toList();
  }

  Future<PurchaseOrderModel?> getOrder(String orderId) async {
    final rows = await db.query('purchase_orders',
        where: 'id = ?', whereArgs: [orderId], limit: 1);
    if (rows.isEmpty) return null;
    return PurchaseOrderModel.fromMap(rows.first);
  }

  Future<List<PurchaseOrderItemModel>> getItems(String orderId) async {
    final rows = await db.query('purchase_order_items',
        where: 'order_id = ?',
        whereArgs: [orderId],
        orderBy: 'product_name ASC');
    return rows.map(PurchaseOrderItemModel.fromMap).toList();
  }

  /// Header + lines in one go — this is what the Orders tab renders.
  Future<List<PurchaseOrderWithItems>> getOrdersWithItems({
    String? supplierId,
    OrderStatus? status,
    int limit = 300,
  }) async {
    final orders =
        await getOrders(supplierId: supplierId, status: status, limit: limit);
    if (orders.isEmpty) return [];

    // One query for every line, then group in memory — avoids N+1.
    final ids = orders.map((o) => o.id).toList();
    final placeholders = List.filled(ids.length, '?').join(',');
    final rows = await db.rawQuery(
        'SELECT * FROM purchase_order_items WHERE order_id IN ($placeholders)',
        ids);

    final grouped = <String, List<PurchaseOrderItemModel>>{};
    for (final r in rows) {
      final item = PurchaseOrderItemModel.fromMap(r);
      grouped.putIfAbsent(item.orderId, () => []).add(item);
    }

    return orders
        .map((o) =>
            PurchaseOrderWithItems(order: o, items: grouped[o.id] ?? const []))
        .toList();
  }

  /// Counts per status, for the filter chips: {pending: 3, shipped: 1, ...}
  Future<Map<OrderStatus, int>> statusCounts({String? supplierId}) async {
    final rows = await db.rawQuery(
      supplierId == null
          ? 'SELECT status, COUNT(*) c FROM purchase_orders GROUP BY status'
          : 'SELECT status, COUNT(*) c FROM purchase_orders WHERE supplier_id = ? GROUP BY status',
      supplierId == null ? null : [supplierId],
    );
    final out = <OrderStatus, int>{};
    for (final r in rows) {
      out[OrderStatusX.from(r['status'] as String)] = (r['c'] as int?) ?? 0;
    }
    return out;
  }

  /// Total value of everything still on order (pending + shipped).
  Future<double> openOrdersValue({String? supplierId}) async {
    final rows = await db.rawQuery(
      supplierId == null
          ? "SELECT SUM(total) t FROM purchase_orders WHERE status IN ('pending','shipped')"
          : "SELECT SUM(total) t FROM purchase_orders WHERE status IN ('pending','shipped') AND supplier_id = ?",
      supplierId == null ? null : [supplierId],
    );
    return (rows.first['t'] as num? ?? 0).toDouble();
  }

  // ═══════════════════════════════════════════════════════════════════════════
  //  Writes
  // ═══════════════════════════════════════════════════════════════════════════

  /// Create an order. Stock and supplier balance are NOT touched.
  Future<void> createOrder({
    required PurchaseOrderModel order,
    required List<PurchaseOrderItemModel> items,
  }) async {
    await db.transaction((txn) async {
      await txn.insert('purchase_orders', order.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace);
      for (final it in items) {
        await txn.insert('purchase_order_items', it.toMap(),
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }

  /// Replace the lines of an order that hasn't been received yet.
  Future<void> updateOrderItems({
    required String orderId,
    required List<PurchaseOrderItemModel> items,
  }) async {
    final total = items.fold<double>(0, (s, i) => s + i.subtotal);
    await db.transaction((txn) async {
      await txn.delete('purchase_order_items',
          where: 'order_id = ?', whereArgs: [orderId]);
      for (final it in items) {
        await txn.insert('purchase_order_items', it.toMap(),
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await txn.update('purchase_orders', {'total': total},
          where: 'id = ?', whereArgs: [orderId]);
    });
  }

  Future<void> updateOrder(PurchaseOrderModel order) async {
    await db.update('purchase_orders', order.toMap(),
        where: 'id = ?', whereArgs: [order.id]);
  }

  /// Move pending → shipped, or anything → cancelled.
  /// Do NOT use this for `received` — call receiveOrder() instead.
  Future<void> setStatus(String orderId, OrderStatus status) async {
    await db.update(
      'purchase_orders',
      {
        'status': status.value,
        if (status == OrderStatus.received) 'received_at': _now(),
      },
      where: 'id = ?',
      whereArgs: [orderId],
    );
  }

  Future<void> setExpectedDate(String orderId, DateTime? date) async {
    await db.update('purchase_orders', {'expected_at': date?.toIso8601String()},
        where: 'id = ?', whereArgs: [orderId]);
  }

  Future<void> deleteOrder(String orderId) async {
    await db.transaction((txn) async {
      await txn.delete('purchase_order_items',
          where: 'order_id = ?', whereArgs: [orderId]);
      await txn
          .delete('purchase_orders', where: 'id = ?', whereArgs: [orderId]);
    });
  }

  // ═══════════════════════════════════════════════════════════════════════════
  //  RECEIVE — the only method that moves stock and money
  // ═══════════════════════════════════════════════════════════════════════════

  /// Mark an order received.
  ///
  /// [receivedQtys] maps item id → qty that actually arrived. Anything not in
  /// the map is assumed to have arrived in full. Pass a smaller number for a
  /// partial delivery — the bill is raised for what arrived, not what was
  /// ordered.
  ///
  /// In one transaction this:
  ///   1. writes received_qty on each line
  ///   2. adds received_qty to products.stock
  ///   3. refreshes product_suppliers.cost_price with the latest cost
  ///   4. inserts a 'bill' row in supplier_payments
  ///   5. bumps suppliers.balance and total_billed
  ///   6. flips the order to received
  ///
  /// Returns the billed amount so the caller can show a snackbar.
  Future<double> receiveOrder({
    required String orderId,
    required String billId, // newId() from the controller
    Map<String, double>? receivedQtys,
    String reference = '',
    String note = '',
  }) async {
    final now = _now();

    final orderRows = await db.query('purchase_orders',
        where: 'id = ?', whereArgs: [orderId], limit: 1);
    if (orderRows.isEmpty) return 0;
    final order = PurchaseOrderModel.fromMap(orderRows.first);

    // Already received — don't double-bill.
    if (order.status == OrderStatus.received) return 0;

    final items = await getItems(orderId);
    if (items.isEmpty) return 0;

    double billed = 0;

    await db.transaction((txn) async {
      for (final it in items) {
        final qty = receivedQtys?[it.id] ?? it.qty;
        if (qty <= 0) {
          await txn.update('purchase_order_items', {'received_qty': 0},
              where: 'id = ?', whereArgs: [it.id]);
          continue;
        }

        billed += qty * it.costPrice;

        // 1. record what arrived
        await txn.update('purchase_order_items', {'received_qty': qty},
            where: 'id = ?', whereArgs: [it.id]);

        // 2. stock up — atomic, so concurrent sales can't clobber it
        await txn.rawUpdate(
          'UPDATE products SET stock = stock + ?, updated_at = ? WHERE id = ?',
          [qty, now, it.productId],
        );

        // 3. keep the supplier's cost for this product current
        if (it.costPrice > 0) {
          await txn.rawUpdate(
            'UPDATE product_suppliers SET cost_price = ? '
            'WHERE product_id = ? AND supplier_id = ?',
            [it.costPrice, it.productId, order.supplierId],
          );
        }
      }

      if (billed > 0) {
        // 4. one bill row for the whole delivery
        await txn.insert('supplier_payments', {
          'id': billId,
          'supplier_id': order.supplierId,
          'amount': billed,
          'type': 'bill',
          'payment_method': '',
          'reference': reference.isEmpty ? order.orderNo : reference,
          'note': note.isEmpty ? 'Received order ${order.orderNo}' : note,
          'created_at': now,
        });

        // 5. supplier now owed
        await txn.rawUpdate('''
          UPDATE suppliers
          SET balance      = balance + ?,
              total_billed = total_billed + ?,
              updated_at   = ?
          WHERE id = ?
        ''', [billed, billed, now, order.supplierId]);
      }

      // 6. close the order
      await txn.update(
        'purchase_orders',
        {'status': OrderStatus.received.value, 'received_at': now},
        where: 'id = ?',
        whereArgs: [orderId],
      );
    });

    return billed;
  }

  // ═══════════════════════════════════════════════════════════════════════════
  //  Supplier comparison — "who should I order this from?"
  // ═══════════════════════════════════════════════════════════════════════════

  /// Every supplier that stocks [productId], sorted by margin, best first.
  /// Joins product_suppliers → suppliers and pulls the sell price from products.
  Future<List<SupplierOption>> getSupplierOptions(String productId) async {
    final prod = await db.query('products',
        columns: ['price'], where: 'id = ?', whereArgs: [productId], limit: 1);
    if (prod.isEmpty) return [];
    final sellPrice = (prod.first['price'] as num? ?? 0).toDouble();

    final rows = await db.rawQuery('''
      SELECT ps.supplier_id, ps.cost_price, ps.is_primary,
             s.name, s.company
      FROM product_suppliers ps
      JOIN suppliers s ON s.id = ps.supplier_id
      WHERE ps.product_id = ? AND s.is_active = 1
    ''', [productId]);

    final options =
        rows.map((r) => SupplierOption.fromRow(r, sellPrice)).toList();

    // Best margin first; suppliers with no cost set sink to the bottom.
    options.sort((a, b) {
      if (a.costPrice <= 0 && b.costPrice > 0) return 1;
      if (b.costPrice <= 0 && a.costPrice > 0) return -1;
      return b.margin.compareTo(a.margin);
    });
    return options;
  }

  /// The cheapest supplier for a product, or null if none are linked.
  Future<SupplierOption?> bestSupplierFor(String productId) async {
    final list = await getSupplierOptions(productId);
    if (list.isEmpty) return null;
    final withCost = list.where((o) => o.costPrice > 0);
    return withCost.isEmpty ? list.first : withCost.first;
  }

  /// Products at or below their low-stock alert, with the best supplier for
  /// each — this is the "what should I reorder?" list.
  Future<List<Map<String, dynamic>>> reorderSuggestions() async {
    final rows = await db.rawQuery('''
      SELECT id, name, emoji, unit, stock, low_stock_alert, price
      FROM products
      WHERE is_active = 1 AND stock <= low_stock_alert
      ORDER BY (stock - low_stock_alert) ASC
    ''');

    final out = <Map<String, dynamic>>[];
    for (final r in rows) {
      final best = await bestSupplierFor(r['id'] as String);
      out.add({...r, 'best': best});
    }
    return out;
  }
}
