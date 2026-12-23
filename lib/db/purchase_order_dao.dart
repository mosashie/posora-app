// lib/src/models/purchase_order_models.dart
//
// Purchase orders — what the dokandar ORDERS from a supplier.
//
// Flow:  pending → shipped → received        (or cancelled at any point)
//
// Nothing touches product stock or the supplier balance until the order is
// marked RECEIVED. On receive: stock goes up by received_qty and a bill is
// recorded against the supplier. That way you never owe money for goods
// that haven't arrived.

import 'package:flutter/material.dart';

// ═══════════════════════════════════════════════════════════════════════════════
//  Status
// ═══════════════════════════════════════════════════════════════════════════════

enum OrderStatus { pending, shipped, received, cancelled }

extension OrderStatusX on OrderStatus {
  String get value {
    switch (this) {
      case OrderStatus.pending:
        return 'pending';
      case OrderStatus.shipped:
        return 'shipped';
      case OrderStatus.received:
        return 'received';
      case OrderStatus.cancelled:
        return 'cancelled';
    }
  }

  static OrderStatus from(String v) => OrderStatus.values
      .firstWhere((e) => e.value == v, orElse: () => OrderStatus.pending);

  String get label {
    switch (this) {
      case OrderStatus.pending:
        return 'Pending';
      case OrderStatus.shipped:
        return 'On the Way';
      case OrderStatus.received:
        return 'Received';
      case OrderStatus.cancelled:
        return 'Cancelled';
    }
  }

  String get emoji {
    switch (this) {
      case OrderStatus.pending:
        return '🕒';
      case OrderStatus.shipped:
        return '🚚';
      case OrderStatus.received:
        return '✅';
      case OrderStatus.cancelled:
        return '❌';
    }
  }

  Color get color {
    switch (this) {
      case OrderStatus.pending:
        return const Color(0xFFFF8C42); // orange
      case OrderStatus.shipped:
        return const Color(0xFF4F6EF7); // blue
      case OrderStatus.received:
        return const Color(0xFF00C896); // green
      case OrderStatus.cancelled:
        return const Color(0xFFFF4D6A); // red
    }
  }

  IconData get icon {
    switch (this) {
      case OrderStatus.pending:
        return Icons.schedule_rounded;
      case OrderStatus.shipped:
        return Icons.local_shipping_rounded;
      case OrderStatus.received:
        return Icons.inventory_rounded;
      case OrderStatus.cancelled:
        return Icons.cancel_rounded;
    }
  }

  /// What the dokandar can move this order to next.
  /// Received and cancelled orders are final.
  List<OrderStatus> get nextOptions {
    switch (this) {
      case OrderStatus.pending:
        return [
          OrderStatus.shipped,
          OrderStatus.received,
          OrderStatus.cancelled
        ];
      case OrderStatus.shipped:
        return [OrderStatus.received, OrderStatus.cancelled];
      case OrderStatus.received:
      case OrderStatus.cancelled:
        return const [];
    }
  }

  bool get isOpen => this == OrderStatus.pending || this == OrderStatus.shipped;
  bool get isFinal => !isOpen;
}

// ═══════════════════════════════════════════════════════════════════════════════
//  PurchaseOrderModel — the order header
// ═══════════════════════════════════════════════════════════════════════════════

class PurchaseOrderModel {
  final String id;
  final String supplierId;
  final String orderNo; // e.g. PO-1001
  final OrderStatus status;
  final double total; // sum of item subtotals when ordered
  final String note;
  final DateTime createdAt;
  final DateTime? expectedAt; // null = no date promised
  final DateTime? receivedAt; // set when status becomes received

  const PurchaseOrderModel({
    required this.id,
    required this.supplierId,
    required this.orderNo,
    this.status = OrderStatus.pending,
    this.total = 0,
    this.note = '',
    required this.createdAt,
    this.expectedAt,
    this.receivedAt,
  });

  // ── Date helpers ──────────────────────────────────────────────────────────

  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec'
  ];

  static String fmtDate(DateTime d) =>
      '${d.day} ${_months[d.month - 1]} ${d.year}';

  String get createdLabel => fmtDate(createdAt);
  String? get expectedLabel => expectedAt == null ? null : fmtDate(expectedAt!);
  String? get receivedLabel => receivedAt == null ? null : fmtDate(receivedAt!);

  /// Days until (positive) or past (negative) the expected date.
  int? get daysUntilExpected {
    if (expectedAt == null) return null;
    final today = DateTime.now();
    final d0 = DateTime(today.year, today.month, today.day);
    final d1 = DateTime(expectedAt!.year, expectedAt!.month, expectedAt!.day);
    return d1.difference(d0).inDays;
  }

  /// Still open and the promised date has passed.
  bool get isLate {
    if (!status.isOpen) return false;
    final d = daysUntilExpected;
    return d != null && d < 0;
  }

  /// Short line for the order card, e.g. "Due in 2 days" / "3 days late".
  String get dueLabel {
    if (status == OrderStatus.received) {
      return receivedLabel == null ? 'Received' : 'Received $receivedLabel';
    }
    if (status == OrderStatus.cancelled) return 'Cancelled';
    final d = daysUntilExpected;
    if (d == null) return 'No date set';
    if (d < 0) return '${-d} ${-d == 1 ? 'day' : 'days'} late';
    if (d == 0) return 'Expected today';
    if (d == 1) return 'Expected tomorrow';
    return 'Expected in $d days';
  }

  Color get dueColor {
    if (status == OrderStatus.received) return const Color(0xFF00C896);
    if (status == OrderStatus.cancelled) return const Color(0xFF8B95A8);
    if (isLate) return const Color(0xFFFF4D6A);
    final d = daysUntilExpected;
    if (d != null && d <= 1) return const Color(0xFFFF8C42);
    return const Color(0xFF8B95A8);
  }

  PurchaseOrderModel copyWith({
    OrderStatus? status,
    double? total,
    String? note,
    DateTime? expectedAt,
    DateTime? receivedAt,
    bool clearExpected = false,
    bool clearReceived = false,
  }) =>
      PurchaseOrderModel(
        id: id,
        supplierId: supplierId,
        orderNo: orderNo,
        createdAt: createdAt,
        status: status ?? this.status,
        total: total ?? this.total,
        note: note ?? this.note,
        expectedAt: clearExpected ? null : (expectedAt ?? this.expectedAt),
        receivedAt: clearReceived ? null : (receivedAt ?? this.receivedAt),
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'supplier_id': supplierId,
        'order_no': orderNo,
        'status': status.value,
        'total': total,
        'note': note,
        'created_at': createdAt.toIso8601String(),
        'expected_at': expectedAt?.toIso8601String(),
        'received_at': receivedAt?.toIso8601String(),
      };

  factory PurchaseOrderModel.fromMap(Map<String, dynamic> m) =>
      PurchaseOrderModel(
        id: m['id'] as String,
        supplierId: m['supplier_id'] as String,
        orderNo: m['order_no'] as String,
        status: OrderStatusX.from(m['status'] as String? ?? 'pending'),
        total: (m['total'] as num? ?? 0).toDouble(),
        note: m['note'] as String? ?? '',
        createdAt: DateTime.parse(m['created_at'] as String),
        expectedAt: m['expected_at'] != null
            ? DateTime.tryParse(m['expected_at'] as String)
            : null,
        receivedAt: m['received_at'] != null
            ? DateTime.tryParse(m['received_at'] as String)
            : null,
      );
}

// ═══════════════════════════════════════════════════════════════════════════════
//  PurchaseOrderItemModel — one line of an order
// ═══════════════════════════════════════════════════════════════════════════════

class PurchaseOrderItemModel {
  final String id;
  final String orderId;
  final String productId;
  final String productName;
  final String unit; // 'kg', 'pcs' — copied from the product
  final double qty; // ordered
  final double receivedQty; // what actually arrived (partial delivery)
  final double costPrice; // per unit, from this supplier
  final double subtotal; // qty * costPrice at order time

  const PurchaseOrderItemModel({
    required this.id,
    required this.orderId,
    required this.productId,
    required this.productName,
    this.unit = 'pcs',
    required this.qty,
    this.receivedQty = 0,
    required this.costPrice,
    required this.subtotal,
  });

  /// "0.5" not "0.500", "2" not "2.0"
  static String fmtQty(double v) {
    if (v == v.roundToDouble()) return v.toStringAsFixed(0);
    return v
        .toStringAsFixed(3)
        .replaceFirst(RegExp(r'0+$'), '')
        .replaceFirst(RegExp(r'\.$'), '');
  }

  String get qtyLabel => fmtQty(qty);
  String get receivedQtyLabel => fmtQty(receivedQty);
  String get qtyWithUnit => '$qtyLabel $unit';

  /// What actually gets billed once received.
  double get receivedSubtotal => receivedQty * costPrice;

  /// Ordered 20, got 15 → short by 5.
  double get shortQty => (qty - receivedQty).clamp(0.0, double.infinity);
  bool get isShort => shortQty > 0;

  PurchaseOrderItemModel copyWith({
    double? qty,
    double? receivedQty,
    double? costPrice,
    double? subtotal,
  }) =>
      PurchaseOrderItemModel(
        id: id,
        orderId: orderId,
        productId: productId,
        productName: productName,
        unit: unit,
        qty: qty ?? this.qty,
        receivedQty: receivedQty ?? this.receivedQty,
        costPrice: costPrice ?? this.costPrice,
        subtotal: subtotal ?? this.subtotal,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'order_id': orderId,
        'product_id': productId,
        'product_name': productName,
        'unit': unit,
        'qty': qty,
        'received_qty': receivedQty,
        'cost_price': costPrice,
        'subtotal': subtotal,
      };

  factory PurchaseOrderItemModel.fromMap(Map<String, dynamic> m) =>
      PurchaseOrderItemModel(
        id: m['id'] as String,
        orderId: m['order_id'] as String,
        productId: m['product_id'] as String,
        productName: m['product_name'] as String,
        unit: m['unit'] as String? ?? 'pcs',
        qty: (m['qty'] as num? ?? 0).toDouble(),
        receivedQty: (m['received_qty'] as num? ?? 0).toDouble(),
        costPrice: (m['cost_price'] as num? ?? 0).toDouble(),
        subtotal: (m['subtotal'] as num? ?? 0).toDouble(),
      );
}

// ═══════════════════════════════════════════════════════════════════════════════
//  PurchaseOrderWithItems — header + lines, what the UI actually renders
// ═══════════════════════════════════════════════════════════════════════════════

class PurchaseOrderWithItems {
  final PurchaseOrderModel order;
  final List<PurchaseOrderItemModel> items;

  const PurchaseOrderWithItems({required this.order, required this.items});

  int get itemCount => items.length;
  double get itemsTotal => items.fold(0.0, (s, i) => s + i.subtotal);
  double get receivedTotal => items.fold(0.0, (s, i) => s + i.receivedSubtotal);
  bool get hasShortages => items.any((i) => i.isShort);

  /// One-line summary for the collapsed card:
  /// "Rice 1kg ×20, Sugar ×5 +2 more"
  String get itemsSummary {
    if (items.isEmpty) return 'No items';
    final head = items.take(2).map((i) => '${i.productName} ×${i.qtyLabel}');
    final rest = items.length - 2;
    return rest > 0 ? '${head.join(', ')}  +$rest more' : head.join(', ');
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  SupplierOption — one supplier's offer for a product, for the compare sheet
// ═══════════════════════════════════════════════════════════════════════════════

class SupplierOption {
  final String supplierId;
  final String supplierName;
  final String company;
  final double costPrice; // what this supplier charges
  final double sellPrice; // what we sell it for
  final bool isPrimary;

  const SupplierOption({
    required this.supplierId,
    required this.supplierName,
    this.company = '',
    required this.costPrice,
    required this.sellPrice,
    this.isPrimary = false,
  });

  /// (sell − cost) / sell × 100
  double get margin => (sellPrice > 0 && costPrice > 0)
      ? ((sellPrice - costPrice) / sellPrice * 100)
      : 0;

  /// Rupees earned per unit.
  double get profitPerUnit => sellPrice - costPrice;

  String get marginLabel => '${margin.toStringAsFixed(1)}%';

  Color get marginColor {
    if (costPrice <= 0) return const Color(0xFF8B95A8);
    if (margin >= 25) return const Color(0xFF00C896); // great
    if (margin >= 15) return const Color(0xFF4F6EF7); // ok
    if (margin >= 5) return const Color(0xFFFF8C42); // thin
    return const Color(0xFFFF4D6A); // bad
  }

  factory SupplierOption.fromRow(Map<String, dynamic> m, double sellPrice) =>
      SupplierOption(
        supplierId: m['supplier_id'] as String,
        supplierName: m['name'] as String,
        company: m['company'] as String? ?? '',
        costPrice: (m['cost_price'] as num? ?? 0).toDouble(),
        sellPrice: sellPrice,
        isPrimary: (m['is_primary'] as int? ?? 0) == 1,
      );
}
