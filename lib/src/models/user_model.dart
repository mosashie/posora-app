// lib/src/models/user_model.dart
//
// Users, roles and permissions.
//
//   • Every user has a ROLE (a preset) and a list of PERMISSIONS (what they
//     may actually do). The Super Admin picks the role and can then switch
//     single permissions on or off for that person.
//   • The Super Admin always has every permission, plus user management.

import 'package:flutter/material.dart';

// ─── Roles ───────────────────────────────────────────────────────────────────

enum UserRole {
  superAdmin('super_admin', 'Super Admin', Color(0xFFFF4D6A)),
  admin('admin', 'Admin', Color(0xFF4F6EF7)),
  manager('manager', 'Manager', Color(0xFFFF8C42)),
  salesman('salesman', 'Salesman', Color(0xFF00C896));

  final String value;
  final String label;
  final Color color;
  const UserRole(this.value, this.label, this.color);

  static UserRole fromValue(String? v) => UserRole.values
      .firstWhere((r) => r.value == v, orElse: () => UserRole.salesman);
}

// ─── Permissions ─────────────────────────────────────────────────────────────

class PermissionDef {
  final String key;
  final String label;
  final String hint;
  final String group;
  const PermissionDef(this.key, this.label, this.group, [this.hint = '']);
}

class Perm {
  Perm._();
  static const dashboard = 'dashboard.view';
  static const posSell = 'pos.sell';
  static const posDiscount = 'pos.discount';
  static const productsView = 'products.view';
  static const productsEdit = 'products.edit';
  static const productsCost = 'products.cost';
  static const stockReceive = 'stock.receive';
  static const customersView = 'customers.view';
  static const kataView = 'kata.view';
  static const salesView = 'sales.view';
  static const salesReturn = 'sales.return';
  static const reportsView = 'reports.view';
  static const expensesView = 'expenses.view';
  static const suppliersView = 'suppliers.view';
  static const settingsView = 'settings.view';

  /// Super Admin only — never a toggle.
  static const usersManage = 'users.manage';

  static const all = <PermissionDef>[
    PermissionDef(dashboard, 'See the dashboard', 'General',
        'Sales and profit overview'),
    PermissionDef(posSell, 'Use the POS (sell)', 'Selling'),
    PermissionDef(posDiscount, 'Give discounts at POS', 'Selling'),
    PermissionDef(salesView, 'See sales history', 'Selling'),
    PermissionDef(salesReturn, 'Process returns', 'Selling',
        'Refund items from a past sale'),
    PermissionDef(customersView, 'Customers', 'Customers'),
    PermissionDef(kataView, 'Kata (customer credit)', 'Customers'),
    PermissionDef(productsView, 'See products and stock', 'Products'),
    PermissionDef(productsEdit, 'Add / edit / delete products', 'Products',
        'Also stock changes and barcodes'),
    PermissionDef(productsCost, 'See purchase price and margin', 'Products'),
    PermissionDef(stockReceive, 'Receive stock (bulk)', 'Products'),
    PermissionDef(suppliersView, 'Suppliers', 'Money'),
    PermissionDef(expensesView, 'Expenses', 'Money'),
    PermissionDef(reportsView, 'Reports and profit', 'Money'),
    PermissionDef(settingsView, 'Settings', 'System'),
  ];

  static Set<String> get allKeys => all.map((p) => p.key).toSet();

  /// Starting permissions for a role. The Super Admin can change them per user.
  static Set<String> presetFor(UserRole role) {
    switch (role) {
      case UserRole.superAdmin:
      case UserRole.admin:
        return allKeys;
      case UserRole.manager:
        return allKeys..remove(settingsView);
      case UserRole.salesman:
        return {
          posSell,
          productsView,
          customersView,
          kataView,
          salesView,
        };
    }
  }
}

// ─── User ────────────────────────────────────────────────────────────────────

class AppUser {
  final String id;
  final String name;
  final String username;
  final UserRole role;
  final String passwordSalt;
  final String passwordHash;
  final Set<String> permissions;
  final bool isActive;
  final String recoverySalt;
  final String recoveryHash;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? lastLogin;

  const AppUser({
    required this.id,
    required this.name,
    required this.username,
    required this.role,
    required this.passwordSalt,
    required this.passwordHash,
    required this.permissions,
    this.isActive = true,
    this.recoverySalt = '',
    this.recoveryHash = '',
    required this.createdAt,
    required this.updatedAt,
    this.lastLogin,
  });

  bool get isSuperAdmin => role == UserRole.superAdmin;

  /// Super Admin can do everything; everyone else only what is ticked.
  bool can(String permission) =>
      isSuperAdmin || permissions.contains(permission);

  String get initials {
    final parts =
        name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.length >= 2) return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    return name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : '?';
  }

  AppUser copyWith({
    String? name,
    String? username,
    UserRole? role,
    String? passwordSalt,
    String? passwordHash,
    Set<String>? permissions,
    bool? isActive,
    String? recoverySalt,
    String? recoveryHash,
    DateTime? lastLogin,
  }) =>
      AppUser(
        id: id,
        createdAt: createdAt,
        updatedAt: DateTime.now(),
        name: name ?? this.name,
        username: username ?? this.username,
        role: role ?? this.role,
        passwordSalt: passwordSalt ?? this.passwordSalt,
        passwordHash: passwordHash ?? this.passwordHash,
        permissions: permissions ?? this.permissions,
        isActive: isActive ?? this.isActive,
        recoverySalt: recoverySalt ?? this.recoverySalt,
        recoveryHash: recoveryHash ?? this.recoveryHash,
        lastLogin: lastLogin ?? this.lastLogin,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'username': username,
        'role': role.value,
        'password_salt': passwordSalt,
        'password_hash': passwordHash,
        'permissions': (permissions.toList()..sort()).join(','),
        'is_active': isActive ? 1 : 0,
        'recovery_salt': recoverySalt,
        'recovery_hash': recoveryHash,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
        'last_login': lastLogin?.toIso8601String(),
      };

  factory AppUser.fromMap(Map<String, dynamic> m) => AppUser(
        id: m['id'] as String,
        name: m['name'] as String,
        username: m['username'] as String,
        role: UserRole.fromValue(m['role'] as String?),
        passwordSalt: m['password_salt'] as String? ?? '',
        passwordHash: m['password_hash'] as String? ?? '',
        permissions: ((m['permissions'] as String?) ?? '')
            .split(',')
            .where((s) => s.trim().isNotEmpty)
            .toSet(),
        isActive: ((m['is_active'] as num?) ?? 1) == 1,
        recoverySalt: m['recovery_salt'] as String? ?? '',
        recoveryHash: m['recovery_hash'] as String? ?? '',
        createdAt: DateTime.parse(m['created_at'] as String),
        updatedAt: DateTime.parse(m['updated_at'] as String),
        lastLogin: m['last_login'] != null
            ? DateTime.tryParse(m['last_login'] as String)
            : null,
      );
}
