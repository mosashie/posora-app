import 'package:flutter/material.dart';
// lib/src/data/models/app_models.dart

// ─── Quantity helper ──────────────────────────────────────────────────────────
// Formats a fractional quantity for display:
//   2.0   → "2"
//   0.5   → "0.5"
//   0.25  → "0.25"
String fmtQty(double v) {
  if (v == v.roundToDouble()) return v.toStringAsFixed(0);
  return v
      .toStringAsFixed(3)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');
}

// ─── Enums ────────────────────────────────────────────────────────────────────

enum TransactionType { sale, payment, kata, refund }

enum ExpenseCategory { salary, bill, other }

enum Recurrence { none, monthly, weekly }

extension TransactionTypeX on TransactionType {
  String get value {
    switch (this) {
      case TransactionType.sale:
        return 'sale';
      case TransactionType.payment:
        return 'payment';
      case TransactionType.kata:
        return 'kata';
      case TransactionType.refund:
        return 'refund';
    }
  }

  static TransactionType from(String v) => TransactionType.values
      .firstWhere((e) => e.value == v, orElse: () => TransactionType.sale);
  String get label {
    switch (this) {
      case TransactionType.sale:
        return 'Sale';
      case TransactionType.payment:
        return 'Payment';
      case TransactionType.kata:
        return 'Kata (Credit)';
      case TransactionType.refund:
        return 'Refund';
    }
  }
}

extension ExpenseCategoryX on ExpenseCategory {
  String get value {
    switch (this) {
      case ExpenseCategory.salary:
        return 'salary';
      case ExpenseCategory.bill:
        return 'bill';
      case ExpenseCategory.other:
        return 'other';
    }
  }

  static ExpenseCategory from(String v) => ExpenseCategory.values
      .firstWhere((e) => e.value == v, orElse: () => ExpenseCategory.other);
  String get label {
    switch (this) {
      case ExpenseCategory.salary:
        return 'Salary';
      case ExpenseCategory.bill:
        return 'Bill';
      case ExpenseCategory.other:
        return 'Other';
    }
  }

  String get emoji {
    switch (this) {
      case ExpenseCategory.salary:
        return '👨‍💼';
      case ExpenseCategory.bill:
        return '🧾';
      case ExpenseCategory.other:
        return '📦';
    }
  }

  Color get color {
    switch (this) {
      case ExpenseCategory.salary:
        return const Color(0xFF4F6EF7);
      case ExpenseCategory.bill:
        return const Color(0xFFFF8C42);
      case ExpenseCategory.other:
        return const Color(0xFF9B59B6);
    }
  }
}

extension RecurrenceX on Recurrence {
  String get value {
    switch (this) {
      case Recurrence.none:
        return 'none';
      case Recurrence.monthly:
        return 'monthly';
      case Recurrence.weekly:
        return 'weekly';
    }
  }

  static Recurrence from(String v) => Recurrence.values
      .firstWhere((e) => e.value == v, orElse: () => Recurrence.none);
  String get label {
    switch (this) {
      case Recurrence.none:
        return 'One-time';
      case Recurrence.monthly:
        return 'Monthly';
      case Recurrence.weekly:
        return 'Weekly';
    }
  }
}

// ─── Category ─────────────────────────────────────────────────────────────────

class CategoryModel {
  final String id;
  final String name;
  final String emoji;
  final String color;
  final DateTime createdAt;

  const CategoryModel({
    required this.id,
    required this.name,
    required this.emoji,
    required this.color,
    required this.createdAt,
  });

  CategoryModel copyWith({String? name, String? emoji, String? color}) =>
      CategoryModel(
        id: id,
        createdAt: createdAt,
        name: name ?? this.name,
        emoji: emoji ?? this.emoji,
        color: color ?? this.color,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'emoji': emoji,
        'color': color,
        'created_at': createdAt.toIso8601String(),
      };

  factory CategoryModel.fromMap(Map<String, dynamic> m) => CategoryModel(
        id: m['id'] as String,
        name: m['name'] as String,
        emoji: m['emoji'] as String,
        color: m['color'] as String,
        createdAt: DateTime.parse(m['created_at'] as String),
      );
}

// ─── Product ──────────────────────────────────────────────────────────────────

class ProductModel {
  final String id;
  final String name;
  final String categoryId;
  final double price;
  final double costPrice;
  final double stock; // ← CHANGED: was int, supports 19.5 kg etc.
  final int lowStockAlert;
  final String emoji;
  final bool isActive;
  final String barcode;
  final String unit;
  final DateTime? expiryDate;
  final DateTime createdAt;
  final DateTime updatedAt;
  // Shoe / clothes stores: one product per size (own stock + barcode)
  final String article;
  final String color;
  final String size;
  final String brand;
  final String gender;
  final String sku;

  /// 8-digit code shared by every colour / size of one article (shoe stores).
  final String articleCode;

  const ProductModel({
    required this.id,
    required this.name,
    required this.categoryId,
    required this.price,
    this.costPrice = 0,
    required this.stock,
    this.lowStockAlert = 5,
    required this.emoji,
    this.isActive = true,
    this.barcode = '',
    this.unit = 'pcs',
    this.expiryDate,
    required this.createdAt,
    required this.updatedAt,
    this.article = '',
    this.color = '',
    this.size = '',
    this.brand = '',
    this.gender = '',
    this.sku = '',
    this.articleCode = '',
  });

  bool get hasVariantInfo =>
      article.isNotEmpty || color.isNotEmpty || size.isNotEmpty;

  double get margin => costPrice > 0 ? ((price - costPrice) / price * 100) : 0;

  // ← NEW: true for kg / g / ltr etc. — sold by weight, allows fractions
  bool get isWeighted => unit != 'pcs';

  // ← NEW: "19.5" not "19.500", "20" not "20.0"
  String get stockLabel => fmtQty(stock);

  bool get isExpired =>
      expiryDate != null && expiryDate!.isBefore(DateTime.now());
  bool get isExpiringSoon {
    if (expiryDate == null) return false;
    final days = expiryDate!.difference(DateTime.now()).inDays;
    return days >= 0 && days <= 5;
  }

  int get daysUntilExpiry =>
      expiryDate?.difference(DateTime.now()).inDays ?? 999;
  Color get expiryColor {
    if (expiryDate == null) return const Color(0xFF8B95A8);
    if (isExpired) return const Color(0xFFFF4D6A);
    if (isExpiringSoon) return const Color(0xFFFF8C42);
    return const Color(0xFF00C896);
  }

  String get expiryLabel {
    if (expiryDate == null) return '';
    if (isExpired) return 'Expired';
    if (daysUntilExpiry == 0) return 'Expires today!';
    if (daysUntilExpiry == 1) return 'Expires tomorrow';
    if (isExpiringSoon) return 'Exp in $daysUntilExpiry days';
    const m = [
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
    return 'Exp ${expiryDate!.day} ${m[expiryDate!.month - 1]} ${expiryDate!.year}';
  }

  ProductModel copyWith({
    String? name,
    String? categoryId,
    double? price,
    double? costPrice,
    double? stock, // ← CHANGED: was int?
    int? lowStockAlert,
    String? emoji,
    bool? isActive,
    String? barcode,
    String? unit,
    DateTime? expiryDate,
    bool clearExpiry = false,
    String? article,
    String? color,
    String? size,
    String? brand,
    String? gender,
    String? sku,
    String? articleCode,
  }) =>
      ProductModel(
        id: id,
        createdAt: createdAt,
        updatedAt: DateTime.now(),
        name: name ?? this.name,
        categoryId: categoryId ?? this.categoryId,
        price: price ?? this.price,
        costPrice: costPrice ?? this.costPrice,
        stock: stock ?? this.stock,
        lowStockAlert: lowStockAlert ?? this.lowStockAlert,
        emoji: emoji ?? this.emoji,
        isActive: isActive ?? this.isActive,
        barcode: barcode ?? this.barcode,
        unit: unit ?? this.unit,
        expiryDate: clearExpiry ? null : (expiryDate ?? this.expiryDate),
        article: article ?? this.article,
        color: color ?? this.color,
        size: size ?? this.size,
        brand: brand ?? this.brand,
        gender: gender ?? this.gender,
        sku: sku ?? this.sku,
        articleCode: articleCode ?? this.articleCode,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'category_id': categoryId,
        'price': price,
        'cost_price': costPrice,
        'stock': stock,
        'low_stock_alert': lowStockAlert,
        'emoji': emoji,
        'is_active': isActive ? 1 : 0,
        'barcode': barcode,
        'unit': unit,
        'expiry_date': expiryDate?.toIso8601String(),
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
        'article': article,
        'color': color,
        'size': size,
        'brand': brand,
        'gender': gender,
        'sku': sku,
        'article_code': articleCode,
      };

  factory ProductModel.fromMap(Map<String, dynamic> m) => ProductModel(
        id: m['id'] as String,
        name: m['name'] as String,
        categoryId: m['category_id'] as String,
        price: (m['price'] as num).toDouble(),
        costPrice: (m['cost_price'] as num).toDouble(),
        stock: (m['stock'] as num).toDouble(), // ← CHANGED: parses int or real
        lowStockAlert: (m['low_stock_alert'] as num).toInt(),
        emoji: m['emoji'] as String,
        isActive: (m['is_active'] as int) == 1,
        barcode: m['barcode'] as String? ?? '',
        unit: m['unit'] as String? ?? 'pcs',
        expiryDate: m['expiry_date'] != null
            ? DateTime.tryParse(m['expiry_date'] as String)
            : null,
        createdAt: DateTime.parse(m['created_at'] as String),
        updatedAt: DateTime.parse(m['updated_at'] as String),
        article: m['article'] as String? ?? '',
        color: m['color'] as String? ?? '',
        size: m['size'] as String? ?? '',
        brand: m['brand'] as String? ?? '',
        gender: m['gender'] as String? ?? '',
        sku: m['sku'] as String? ?? '',
        articleCode: m['article_code'] as String? ?? '',
      );
}

// ─── Customer ─────────────────────────────────────────────────────────────────
// kataBalance: positive = customer owes store (debt)
//              negative = store owes customer (credit/advance)
// kataLimit:   0 = no limit; >0 = max kata allowed before blocking sale

class CustomerModel {
  final String id;
  final String name;
  final String phone;
  final String address;
  final String notes;
  final double kataBalance; // positive=owes store, negative=store owes customer
  final double kataLimit; // ← NEW: 0 = unlimited
  final double totalSpent;
  final int totalVisits;
  final DateTime joinedDate;
  final DateTime? lastVisit;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;

  const CustomerModel({
    required this.id,
    required this.name,
    required this.phone,
    this.address = '',
    this.notes = '',
    this.kataBalance = 0,
    this.kataLimit = 0, // ← NEW: default no limit
    this.totalSpent = 0,
    this.totalVisits = 0,
    required this.joinedDate,
    this.lastVisit,
    this.isActive = true,
    required this.createdAt,
    required this.updatedAt,
  });

  String get initials {
    final parts = name.trim().split(' ');
    if (parts.length >= 2) return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    return name.isNotEmpty ? name[0].toUpperCase() : '?';
  }

  // true if customer has a credit (store owes them money)
  bool get hasCredit => kataBalance < 0;

  // Amount the store owes the customer (positive number)
  double get creditAmount => kataBalance < 0 ? kataBalance.abs() : 0;

  // Amount the customer owes the store (positive number)
  double get debtAmount => kataBalance > 0 ? kataBalance : 0;

  // Is kata limit set and will adding [amount] exceed it?
  bool wouldExceedLimit(double amount) {
    if (kataLimit <= 0) return false; // no limit
    return (kataBalance + amount) > kataLimit;
  }

  // Remaining kata capacity
  double get kataRemaining {
    if (kataLimit <= 0) return double.infinity;
    return (kataLimit - kataBalance).clamp(0, double.infinity);
  }

  CustomerModel copyWith({
    String? name,
    String? phone,
    String? address,
    String? notes,
    double? kataBalance,
    double? kataLimit,
    double? totalSpent,
    int? totalVisits,
    DateTime? lastVisit,
    bool? isActive,
  }) =>
      CustomerModel(
        id: id,
        joinedDate: joinedDate,
        createdAt: createdAt,
        updatedAt: DateTime.now(),
        name: name ?? this.name,
        phone: phone ?? this.phone,
        address: address ?? this.address,
        notes: notes ?? this.notes,
        kataBalance: kataBalance ?? this.kataBalance,
        kataLimit: kataLimit ?? this.kataLimit,
        totalSpent: totalSpent ?? this.totalSpent,
        totalVisits: totalVisits ?? this.totalVisits,
        lastVisit: lastVisit ?? this.lastVisit,
        isActive: isActive ?? this.isActive,
      );

  Map<String, dynamic> toMap() => {
        'id': id, 'name': name, 'phone': phone,
        'address': address, 'notes': notes,
        'kata_balance': kataBalance,
        'kata_limit': kataLimit, // ← NEW
        'total_spent': totalSpent,
        'total_visits': totalVisits,
        'joined_date': joinedDate.toIso8601String(),
        'last_visit': lastVisit?.toIso8601String(),
        'is_active': isActive ? 1 : 0,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };

  factory CustomerModel.fromMap(Map<String, dynamic> m) => CustomerModel(
        id: m['id'] as String,
        name: m['name'] as String,
        phone: m['phone'] as String,
        address: m['address'] as String? ?? '',
        notes: m['notes'] as String? ?? '',
        kataBalance: (m['kata_balance'] as num).toDouble(),
        kataLimit: (m['kata_limit'] as num? ?? 0).toDouble(), // ← NEW
        totalSpent: (m['total_spent'] as num).toDouble(),
        totalVisits: m['total_visits'] as int,
        joinedDate: DateTime.parse(m['joined_date'] as String),
        lastVisit: m['last_visit'] != null
            ? DateTime.parse(m['last_visit'] as String)
            : null,
        isActive: (m['is_active'] as int) == 1,
        createdAt: DateTime.parse(m['created_at'] as String),
        updatedAt: DateTime.parse(m['updated_at'] as String),
      );
}

// ─── Sale (header) ────────────────────────────────────────────────────────────

class SaleModel {
  final String id;
  final String invoiceNo;
  final String? customerId;
  final double subtotal;
  final double discountPct;
  final double discountAmount;
  final double taxPct;
  final double taxAmount;
  final double total;
  final double cashReceived;
  final double change;
  final String paymentMethod;
  final String note;
  final DateTime createdAt;

  /// Who made the sale (snapshot of the name, so it survives user changes).
  final String userId;
  final String userName;

  const SaleModel({
    required this.id,
    required this.invoiceNo,
    this.customerId,
    required this.subtotal,
    this.discountPct = 0,
    this.discountAmount = 0,
    this.taxPct = 0,
    this.taxAmount = 0,
    required this.total,
    this.cashReceived = 0,
    this.change = 0,
    required this.paymentMethod,
    this.note = '',
    required this.createdAt,
    this.userId = '',
    this.userName = '',
  });

  /// Same sale with another invoice number (used when two PCs picked the
  /// same number at the same moment — see SaleDao.completeSale).
  SaleModel withInvoiceNo(String no) => SaleModel(
        id: id,
        invoiceNo: no,
        customerId: customerId,
        subtotal: subtotal,
        discountPct: discountPct,
        discountAmount: discountAmount,
        taxPct: taxPct,
        taxAmount: taxAmount,
        total: total,
        cashReceived: cashReceived,
        change: change,
        paymentMethod: paymentMethod,
        note: note,
        createdAt: createdAt,
        userId: userId,
        userName: userName,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'invoice_no': invoiceNo,
        'customer_id': customerId,
        'subtotal': subtotal,
        'discount_pct': discountPct,
        'discount_amount': discountAmount,
        'tax_pct': taxPct,
        'tax_amount': taxAmount,
        'total': total,
        'cash_received': cashReceived,
        'change_amount': change,
        'payment_method': paymentMethod,
        'note': note,
        'created_at': createdAt.toIso8601String(),
        'user_id': userId,
        'user_name': userName,
      };

  factory SaleModel.fromMap(Map<String, dynamic> m) => SaleModel(
        id: m['id'] as String,
        invoiceNo: m['invoice_no'] as String,
        customerId: m['customer_id'] as String?,
        subtotal: (m['subtotal'] as num).toDouble(),
        discountPct: (m['discount_pct'] as num).toDouble(),
        discountAmount: (m['discount_amount'] as num).toDouble(),
        taxPct: (m['tax_pct'] as num).toDouble(),
        taxAmount: (m['tax_amount'] as num).toDouble(),
        total: (m['total'] as num).toDouble(),
        cashReceived: (m['cash_received'] as num).toDouble(),
        change: (m['change_amount'] as num).toDouble(),
        paymentMethod: m['payment_method'] as String,
        note: m['note'] as String? ?? '',
        createdAt: DateTime.parse(m['created_at'] as String),
        userId: m['user_id'] as String? ?? '',
        userName: m['user_name'] as String? ?? '',
      );
}

// ─── Sale item ────────────────────────────────────────────────────────────────

class SaleItemModel {
  final String id;
  final String saleId;
  final String productId;
  final String productName;
  final double unitPrice;
  final double quantity; // ← CHANGED: was int, supports 0.5 kg etc.
  final double discountPct;
  final double subtotal;

  /// Product cost price per unit AT THE TIME OF SALE (0 = unknown; the DAO
  /// fills it from the product when saving). Used for real profit.
  final double costPrice;

  const SaleItemModel({
    required this.id,
    required this.saleId,
    required this.productId,
    required this.productName,
    required this.unitPrice,
    required this.quantity,
    this.discountPct = 0,
    required this.subtotal,
    this.costPrice = 0,
  });

  // ← NEW: "0.5" not "0.500", "2" not "2.0"
  String get qtyLabel => fmtQty(quantity);

  Map<String, dynamic> toMap() => {
        'id': id,
        'sale_id': saleId,
        'product_id': productId,
        'product_name': productName,
        'unit_price': unitPrice,
        'quantity': quantity,
        'discount_pct': discountPct,
        'subtotal': subtotal,
        'cost_price': costPrice,
      };

  factory SaleItemModel.fromMap(Map<String, dynamic> m) => SaleItemModel(
        id: m['id'] as String,
        saleId: m['sale_id'] as String,
        productId: m['product_id'] as String,
        productName: m['product_name'] as String,
        unitPrice: (m['unit_price'] as num).toDouble(),
        quantity:
            (m['quantity'] as num).toDouble(), // ← CHANGED: parses int or real
        discountPct: (m['discount_pct'] as num).toDouble(),
        subtotal: (m['subtotal'] as num).toDouble(),
        costPrice: (m['cost_price'] as num?)?.toDouble() ?? 0,
      );
}

// ─── Kata payment ─────────────────────────────────────────────────────────────

class KataPaymentModel {
  final String id;
  final String customerId;
  final String? saleId;
  final double amount;
  final String paymentMethod;
  final String note;
  final TransactionType type;
  final DateTime createdAt;

  const KataPaymentModel({
    required this.id,
    required this.customerId,
    this.saleId,
    required this.amount,
    required this.paymentMethod,
    this.note = '',
    required this.type,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'customer_id': customerId,
        'sale_id': saleId,
        'amount': amount,
        'payment_method': paymentMethod,
        'note': note,
        'type': type.value,
        'created_at': createdAt.toIso8601String(),
      };

  factory KataPaymentModel.fromMap(Map<String, dynamic> m) => KataPaymentModel(
        id: m['id'] as String,
        customerId: m['customer_id'] as String,
        saleId: m['sale_id'] as String?,
        amount: (m['amount'] as num).toDouble(),
        paymentMethod: m['payment_method'] as String,
        note: m['note'] as String? ?? '',
        type: TransactionTypeX.from(m['type'] as String),
        createdAt: DateTime.parse(m['created_at'] as String),
      );
}

// ─── Expense ──────────────────────────────────────────────────────────────────

class ExpenseModel {
  final String id;
  final String title;
  final String description;
  final ExpenseCategory category;
  final double amount;
  final DateTime date;
  final Recurrence recurrence;
  final String paidTo;
  final String paymentMethod;
  final bool isPaid;
  final DateTime createdAt;
  final DateTime updatedAt;

  const ExpenseModel({
    required this.id,
    required this.title,
    this.description = '',
    required this.category,
    required this.amount,
    required this.date,
    this.recurrence = Recurrence.none,
    this.paidTo = '',
    this.paymentMethod = 'Cash',
    this.isPaid = true,
    required this.createdAt,
    required this.updatedAt,
  });

  ExpenseModel copyWith({
    String? title,
    String? description,
    ExpenseCategory? category,
    double? amount,
    DateTime? date,
    Recurrence? recurrence,
    String? paidTo,
    String? paymentMethod,
    bool? isPaid,
  }) =>
      ExpenseModel(
        id: id,
        createdAt: createdAt,
        updatedAt: DateTime.now(),
        title: title ?? this.title,
        description: description ?? this.description,
        category: category ?? this.category,
        amount: amount ?? this.amount,
        date: date ?? this.date,
        recurrence: recurrence ?? this.recurrence,
        paidTo: paidTo ?? this.paidTo,
        paymentMethod: paymentMethod ?? this.paymentMethod,
        isPaid: isPaid ?? this.isPaid,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'description': description,
        'category': category.value,
        'amount': amount,
        'date': date.toIso8601String(),
        'recurrence': recurrence.value,
        'paid_to': paidTo,
        'payment_method': paymentMethod,
        'is_paid': isPaid ? 1 : 0,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };

  factory ExpenseModel.fromMap(Map<String, dynamic> m) => ExpenseModel(
        id: m['id'] as String,
        title: m['title'] as String,
        description: m['description'] as String? ?? '',
        category: ExpenseCategoryX.from(m['category'] as String),
        amount: (m['amount'] as num).toDouble(),
        date: DateTime.parse(m['date'] as String),
        recurrence: RecurrenceX.from(m['recurrence'] as String? ?? 'none'),
        paidTo: m['paid_to'] as String? ?? '',
        paymentMethod: m['payment_method'] as String? ?? 'Cash',
        isPaid: (m['is_paid'] as int) == 1,
        createdAt: DateTime.parse(m['created_at'] as String),
        updatedAt: DateTime.parse(m['updated_at'] as String),
      );
}

// ─── Settings ─────────────────────────────────────────────────────────────────

class AppSettings {
  final String businessName;
  final String ownerName;
  final String phone;
  final String address;
  final String taxNumber;
  final String email;
  final String currency;
  final bool taxEnabled;
  final double taxRate;
  final bool kataEnabled;
  final bool receiptEnabled;
  final bool lowStockAlert;
  final int lowStockQty;
  final bool notifyLowStock;
  final bool notifyKataDue;
  final int kataDueDays;
  final bool notifyDailySales;
  final String themeMode;
  final String pinHash;
  final bool compactMode;

  /// Store type key (see StoreProfile). Empty until the setup wizard is done.
  final String storeType;

  /// false until the first-run setup wizard has been completed.
  final bool setupDone;

  const AppSettings({
    this.businessName = 'DukanPOS',
    this.ownerName = '',
    this.phone = '',
    this.address = '',
    this.taxNumber = '',
    this.email = '',
    this.currency = 'PKR',
    this.taxEnabled = false,
    this.taxRate = 17.0,
    this.kataEnabled = true,
    this.receiptEnabled = true,
    this.lowStockAlert = true,
    this.lowStockQty = 5,
    this.notifyLowStock = true,
    this.notifyKataDue = true,
    this.kataDueDays = 30,
    this.notifyDailySales = true,
    this.themeMode = 'dark',
    this.pinHash = '',
    this.compactMode = false,
    this.storeType = '',
    this.setupDone = false,
  });

  AppSettings copyWith({
    String? businessName,
    String? ownerName,
    String? phone,
    String? address,
    String? taxNumber,
    String? currency,
    bool? taxEnabled,
    double? taxRate,
    bool? kataEnabled,
    bool? receiptEnabled,
    bool? lowStockAlert,
    int? lowStockQty,
    bool? notifyLowStock,
    bool? notifyKataDue,
    int? kataDueDays,
    bool? notifyDailySales,
    String? themeMode,
    String? pinHash,
    bool? compactMode,
    String? storeType,
    bool? setupDone,
  }) =>
      AppSettings(
        businessName: businessName ?? this.businessName,
        ownerName: ownerName ?? this.ownerName,
        phone: phone ?? this.phone,
        address: address ?? this.address,
        taxNumber: taxNumber ?? this.taxNumber,
        email: email,
        currency: currency ?? this.currency,
        taxEnabled: taxEnabled ?? this.taxEnabled,
        taxRate: taxRate ?? this.taxRate,
        kataEnabled: kataEnabled ?? this.kataEnabled,
        receiptEnabled: receiptEnabled ?? this.receiptEnabled,
        lowStockAlert: lowStockAlert ?? this.lowStockAlert,
        lowStockQty: lowStockQty ?? this.lowStockQty,
        notifyLowStock: notifyLowStock ?? this.notifyLowStock,
        notifyKataDue: notifyKataDue ?? this.notifyKataDue,
        kataDueDays: kataDueDays ?? this.kataDueDays,
        notifyDailySales: notifyDailySales ?? this.notifyDailySales,
        themeMode: themeMode ?? this.themeMode,
        pinHash: pinHash ?? this.pinHash,
        compactMode: compactMode ?? this.compactMode,
        storeType: storeType ?? this.storeType,
        setupDone: setupDone ?? this.setupDone,
      );

  Map<String, dynamic> toMap() => {
        'id': 1,
        'business_name': businessName,
        'owner_name': ownerName,
        'phone': phone,
        'address': address,
        'tax_number': taxNumber,
        'email': email,
        'currency': currency,
        'tax_enabled': taxEnabled ? 1 : 0,
        'tax_rate': taxRate,
        'kata_enabled': kataEnabled ? 1 : 0,
        'receipt_enabled': receiptEnabled ? 1 : 0,
        'low_stock_alert': lowStockAlert ? 1 : 0,
        'low_stock_qty': lowStockQty,
        'notify_low_stock': notifyLowStock ? 1 : 0,
        'notify_kata_due': notifyKataDue ? 1 : 0,
        'kata_due_days': kataDueDays,
        'notify_daily': notifyDailySales ? 1 : 0,
        'theme_mode': themeMode,
        'pin_hash': pinHash,
        'compact_mode': compactMode ? 1 : 0,
        'store_type': storeType,
        'setup_done': setupDone ? 1 : 0,
      };

  factory AppSettings.fromMap(Map<String, dynamic> m) => AppSettings(
        businessName: m['business_name'] as String? ?? 'DukanPOS',
        ownerName: m['owner_name'] as String? ?? '',
        phone: m['phone'] as String? ?? '',
        address: m['address'] as String? ?? '',
        taxNumber: m['tax_number'] as String? ?? '',
        email: m['email'] as String? ?? '',
        currency: m['currency'] as String? ?? 'PKR',
        taxEnabled: (m['tax_enabled'] as int? ?? 0) == 1,
        taxRate: (m['tax_rate'] as num? ?? 17).toDouble(),
        kataEnabled: (m['kata_enabled'] as int? ?? 1) == 1,
        receiptEnabled: (m['receipt_enabled'] as int? ?? 1) == 1,
        lowStockAlert: (m['low_stock_alert'] as int? ?? 1) == 1,
        lowStockQty: m['low_stock_qty'] as int? ?? 5,
        notifyLowStock: (m['notify_low_stock'] as int? ?? 1) == 1,
        notifyKataDue: (m['notify_kata_due'] as int? ?? 1) == 1,
        kataDueDays: m['kata_due_days'] as int? ?? 30,
        notifyDailySales: (m['notify_daily'] as int? ?? 1) == 1,
        themeMode: m['theme_mode'] as String? ?? 'dark',
        pinHash: m['pin_hash'] as String? ?? '',
        compactMode: (m['compact_mode'] as int? ?? 0) == 1,
        storeType: m['store_type'] as String? ?? '',
        setupDone: (m['setup_done'] as int? ?? 0) == 1,
      );
}

// ─── Compatibility ────────────────────────────────────────────────────────────

extension CustomerModelCompat on CustomerModel {
  List<dynamic> get transactions => const [];
}
