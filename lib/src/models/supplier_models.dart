import 'package:flutter/material.dart';

// ═══════════════════════════════════════════════════════════════════════════════
//  SupplierModel
// ═══════════════════════════════════════════════════════════════════════════════
// balance: positive = we owe supplier (their bill), negative = they owe us

class SupplierModel {
  final String id;
  final String name;
  final String phone;
  final String company;
  final String address;
  final String notes;
  final double balance; // total outstanding we owe them
  final double totalBilled; // cumulative bills from supplier
  final double totalPaid; // cumulative payments we made
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;

  const SupplierModel({
    required this.id,
    required this.name,
    this.phone = '',
    this.company = '',
    this.address = '',
    this.notes = '',
    this.balance = 0,
    this.totalBilled = 0,
    this.totalPaid = 0,
    this.isActive = true,
    required this.createdAt,
    required this.updatedAt,
  });

  String get initials {
    final parts = name.trim().split(' ');
    if (parts.length >= 2) return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    return name.isNotEmpty ? name[0].toUpperCase() : '?';
  }

  bool get hasBalance => balance > 0;

  Color get balanceColor {
    if (balance <= 0) return const Color(0xFF00C896); // clear / they owe us
    if (balance > 50000) return const Color(0xFFFF4D6A); // high
    if (balance > 10000) return const Color(0xFFFF8C42); // medium
    return const Color(0xFF4F6EF7); // low
  }

  SupplierModel copyWith({
    String? name,
    String? phone,
    String? company,
    String? address,
    String? notes,
    double? balance,
    double? totalBilled,
    double? totalPaid,
    bool? isActive,
  }) =>
      SupplierModel(
        id: id,
        createdAt: createdAt,
        updatedAt: DateTime.now(),
        name: name ?? this.name,
        phone: phone ?? this.phone,
        company: company ?? this.company,
        address: address ?? this.address,
        notes: notes ?? this.notes,
        balance: balance ?? this.balance,
        totalBilled: totalBilled ?? this.totalBilled,
        totalPaid: totalPaid ?? this.totalPaid,
        isActive: isActive ?? this.isActive,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'phone': phone,
        'company': company,
        'address': address,
        'notes': notes,
        'balance': balance,
        'total_billed': totalBilled,
        'total_paid': totalPaid,
        'is_active': isActive ? 1 : 0,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };

  factory SupplierModel.fromMap(Map<String, dynamic> m) => SupplierModel(
        id: m['id'] as String,
        name: m['name'] as String,
        phone: m['phone'] as String? ?? '',
        company: m['company'] as String? ?? '',
        address: m['address'] as String? ?? '',
        notes: m['notes'] as String? ?? '',
        balance: (m['balance'] as num? ?? 0).toDouble(),
        totalBilled: (m['total_billed'] as num? ?? 0).toDouble(),
        totalPaid: (m['total_paid'] as num? ?? 0).toDouble(),
        isActive: (m['is_active'] as int? ?? 1) == 1,
        createdAt: DateTime.parse(m['created_at'] as String),
        updatedAt: DateTime.parse(m['updated_at'] as String),
      );
}

// ═══════════════════════════════════════════════════════════════════════════════
//  SupplierPaymentModel — every bill and every payment stored here
// ═══════════════════════════════════════════════════════════════════════════════

enum SupplierTxnType { bill, payment }

extension SupplierTxnTypeX on SupplierTxnType {
  String get value => this == SupplierTxnType.bill ? 'bill' : 'payment';
  static SupplierTxnType from(String v) =>
      v == 'bill' ? SupplierTxnType.bill : SupplierTxnType.payment;

  String get label =>
      this == SupplierTxnType.bill ? 'Bill Received' : 'Payment Made';

  Color get color => this == SupplierTxnType.bill
      ? const Color(0xFFFF4D6A) // bill = we owe more (red)
      : const Color(0xFF00C896); // payment = we paid (green)

  IconData get icon => this == SupplierTxnType.bill
      ? Icons.receipt_long_rounded
      : Icons.payments_rounded;
}

class SupplierPaymentModel {
  final String id;
  final String supplierId;
  final double amount;
  final SupplierTxnType type;
  final String paymentMethod;
  final String reference; // invoice/bill number
  final String note;
  final DateTime createdAt;

  const SupplierPaymentModel({
    required this.id,
    required this.supplierId,
    required this.amount,
    required this.type,
    this.paymentMethod = 'Cash',
    this.reference = '',
    this.note = '',
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'supplier_id': supplierId,
        'amount': amount,
        'type': type.value,
        'payment_method': paymentMethod,
        'reference': reference,
        'note': note,
        'created_at': createdAt.toIso8601String(),
      };

  factory SupplierPaymentModel.fromMap(Map<String, dynamic> m) =>
      SupplierPaymentModel(
        id: m['id'] as String,
        supplierId: m['supplier_id'] as String,
        amount: (m['amount'] as num).toDouble(),
        type: SupplierTxnTypeX.from(m['type'] as String),
        paymentMethod: m['payment_method'] as String? ?? 'Cash',
        reference: m['reference'] as String? ?? '',
        note: m['note'] as String? ?? '',
        createdAt: DateTime.parse(m['created_at'] as String),
      );
}
