// lib/src/models/staff_models.dart
//
// Employees, their salary payments / advances, and the shop's monthly bills
// (electricity with PESCO reference numbers, gas, rent ...).

DateTime _d(Object? v) =>
    DateTime.tryParse((v ?? '').toString()) ?? DateTime.now();
double _n(Object? v) => (v as num?)?.toDouble() ?? 0;

// ═══════════════════════════════════════════════════════════════════════════════
//  Employee
// ═══════════════════════════════════════════════════════════════════════════════

class Employee {
  static const roles = ['Salesman', 'Helper', 'Cleaner', 'Manager', 'Other'];

  final String id;
  final String name;
  final String phone;
  final String role;
  final double monthlySalary;
  final DateTime joinedDate;
  final bool isActive;

  /// Commission on his own sales, in percent. 0 = no commission (default).
  /// Used only when [userId] points to his Posora login.
  final double commissionPct;

  /// The Posora login of this person (so his sales can be counted).
  final String userId;
  final String notes;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Employee({
    required this.id,
    required this.name,
    this.phone = '',
    this.role = 'Salesman',
    this.monthlySalary = 0,
    required this.joinedDate,
    this.isActive = true,
    this.commissionPct = 0,
    this.userId = '',
    this.notes = '',
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'phone': phone,
        'role': role,
        'monthly_salary': monthlySalary,
        'joined_date': joinedDate.toIso8601String(),
        'is_active': isActive ? 1 : 0,
        'commission_pct': commissionPct,
        'user_id': userId,
        'notes': notes,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };

  factory Employee.fromMap(Map<String, Object?> m) => Employee(
        id: m['id'] as String,
        name: (m['name'] ?? '') as String,
        phone: (m['phone'] ?? '') as String,
        role: (m['role'] ?? 'Other') as String,
        monthlySalary: _n(m['monthly_salary']),
        joinedDate: _d(m['joined_date']),
        isActive: ((m['is_active'] as num?) ?? 1) != 0,
        commissionPct: _n(m['commission_pct']),
        userId: (m['user_id'] ?? '') as String,
        notes: (m['notes'] ?? '') as String,
        createdAt: _d(m['created_at']),
        updatedAt: _d(m['updated_at']),
      );
}

// ═══════════════════════════════════════════════════════════════════════════════
//  Salary payment / advance
// ═══════════════════════════════════════════════════════════════════════════════

class StaffPayment {
  static const kSalary = 'salary';
  static const kAdvance = 'advance';

  final String id;
  final String employeeId;
  final String kind; // salary | advance
  final String month; // 'YYYY-MM' (salary rows)
  final double base; // salary before extras
  final double bonus;
  final double commission;
  final double advanceRepaid; // taken off this salary
  final double amount; // cash really paid out
  final String note;
  final String expenseId; // the expense this payment created
  final DateTime createdAt;

  const StaffPayment({
    required this.id,
    required this.employeeId,
    required this.kind,
    this.month = '',
    this.base = 0,
    this.bonus = 0,
    this.commission = 0,
    this.advanceRepaid = 0,
    required this.amount,
    this.note = '',
    this.expenseId = '',
    required this.createdAt,
  });

  bool get isSalary => kind == kSalary;
  bool get isAdvance => kind == kAdvance;

  Map<String, Object?> toMap() => {
        'id': id,
        'employee_id': employeeId,
        'kind': kind,
        'month': month,
        'base': base,
        'bonus': bonus,
        'commission': commission,
        'advance_repaid': advanceRepaid,
        'amount': amount,
        'note': note,
        'expense_id': expenseId,
        'created_at': createdAt.toIso8601String(),
      };

  factory StaffPayment.fromMap(Map<String, Object?> m) => StaffPayment(
        id: m['id'] as String,
        employeeId: (m['employee_id'] ?? '') as String,
        kind: (m['kind'] ?? kSalary) as String,
        month: (m['month'] ?? '') as String,
        base: _n(m['base']),
        bonus: _n(m['bonus']),
        commission: _n(m['commission']),
        advanceRepaid: _n(m['advance_repaid']),
        amount: _n(m['amount']),
        note: (m['note'] ?? '') as String,
        expenseId: (m['expense_id'] ?? '') as String,
        createdAt: _d(m['created_at']),
      );
}

// ═══════════════════════════════════════════════════════════════════════════════
//  Monthly bill (electricity, gas, rent ...)
// ═══════════════════════════════════════════════════════════════════════════════

class BillAccount {
  static const kinds = [
    'Electricity',
    'Gas',
    'Internet',
    'Water',
    'Rent',
    'Other'
  ];

  final String id;
  final String kind;
  final String name; // "Shop meter 1"
  final String provider; // "PESCO"
  final String referenceNo; // 14-digit PESCO reference number
  final int dueDay; // day of the month the bill is due (1-31)
  final double usualAmount;
  final bool isActive;
  final DateTime createdAt;

  const BillAccount({
    required this.id,
    required this.kind,
    required this.name,
    this.provider = '',
    this.referenceNo = '',
    this.dueDay = 15,
    this.usualAmount = 0,
    this.isActive = true,
    required this.createdAt,
  });

  bool get isPesco =>
      kind == 'Electricity' && provider.trim().toUpperCase() == 'PESCO';

  String get emoji {
    switch (kind) {
      case 'Electricity':
        return '💡';
      case 'Gas':
        return '🔥';
      case 'Internet':
        return '🌐';
      case 'Water':
        return '💧';
      case 'Rent':
        return '🏠';
      default:
        return '🧾';
    }
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'kind': kind,
        'name': name,
        'provider': provider,
        'reference_no': referenceNo,
        'due_day': dueDay,
        'usual_amount': usualAmount,
        'is_active': isActive ? 1 : 0,
        'created_at': createdAt.toIso8601String(),
      };

  factory BillAccount.fromMap(Map<String, Object?> m) => BillAccount(
        id: m['id'] as String,
        kind: (m['kind'] ?? 'Other') as String,
        name: (m['name'] ?? '') as String,
        provider: (m['provider'] ?? '') as String,
        referenceNo: (m['reference_no'] ?? '') as String,
        dueDay: ((m['due_day'] as num?) ?? 15).toInt(),
        usualAmount: _n(m['usual_amount']),
        isActive: ((m['is_active'] as num?) ?? 1) != 0,
        createdAt: _d(m['created_at']),
      );
}

class BillPayment {
  final String id;
  final String billId;
  final String month; // 'YYYY-MM'
  final double amount;
  final String expenseId;
  final DateTime paidAt;

  const BillPayment({
    required this.id,
    required this.billId,
    required this.month,
    required this.amount,
    this.expenseId = '',
    required this.paidAt,
  });

  Map<String, Object?> toMap() => {
        'id': id,
        'bill_id': billId,
        'month': month,
        'amount': amount,
        'expense_id': expenseId,
        'paid_at': paidAt.toIso8601String(),
      };

  factory BillPayment.fromMap(Map<String, Object?> m) => BillPayment(
        id: m['id'] as String,
        billId: (m['bill_id'] ?? '') as String,
        month: (m['month'] ?? '') as String,
        amount: _n(m['amount']),
        expenseId: (m['expense_id'] ?? '') as String,
        paidAt: _d(m['paid_at']),
      );
}

String monthKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}';
