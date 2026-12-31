// lib/src/controllers/auth/auth_controller.dart
//
// Who is logged in, what they may do, and user management for the Super Admin.
// Everything is offline (SQLite). Passwords are salted + hashed, never stored.

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:posora/db/user_dao.dart';
import 'package:posora/src/controllers/dashboard_controller.dart';
import 'package:posora/src/models/user_model.dart';
import 'package:posora/src/services/password_service.dart';
import 'package:posora/src/services/remember_user_service.dart';
import 'package:posora/utils/utils.dart';

/// Result of a login try: [error] is null on success.
class LoginResult {
  final String? error;
  const LoginResult.ok() : error = null;
  const LoginResult.fail(this.error);
  bool get ok => error == null;
}

class AuthController extends GetxController {
  static AuthController get to => Get.find<AuthController>();

  final _dao = UserDao.instance;

  /// false until we know whether any user exists
  final ready = false.obs;
  final hasUsers = false.obs;
  final currentUser = Rxn<AppUser>();
  final users = <AppUser>[].obs;

  // ── Brute-force protection (in memory) ────────────────────────────────────
  static const _maxTries = 5;
  static const _lockFor = Duration(seconds: 30);
  int _failed = 0;
  DateTime? _lockedUntil;

  @override
  void onInit() {
    super.onInit();
    init();
  }

  Future<void> init() async {
    try {
      hasUsers.value = (await _dao.count()) > 0;
    } catch (_) {
      hasUsers.value = false;
    }
    ready.value = true;
  }

  // ── Permissions ───────────────────────────────────────────────────────────
  // Read these inside Obx() and the screen updates by itself on login/logout.

  bool get loggedIn => currentUser.value != null;
  bool get isSuperAdmin => currentUser.value?.isSuperAdmin ?? false;
  bool can(String permission) => currentUser.value?.can(permission) ?? false;
  String get userId => currentUser.value?.id ?? '';
  String get userName => currentUser.value?.name ?? '';

  /// Shows "no permission" and returns false when the user may not do it.
  bool guard(String permission, {String action = 'do this'}) {
    if (can(permission)) return true;
    Get.snackbar('Not allowed', 'You do not have permission to $action.',
        backgroundColor: const Color(0xFF2A1A1A),
        colorText: const Color(0xFFFF4D6A),
        duration: const Duration(seconds: 2));
    return false;
  }

  /// Sidebar index → permission needed to open it (null = always allowed).
  static const Map<int, String?> navPermission = {
    0: Perm.dashboard,
    1: Perm.posSell,
    2: Perm.productsView,
    3: Perm.customersView,
    4: Perm.kataView,
    5: Perm.salesView,
    6: Perm.reportsView,
    7: Perm.expensesView,
    8: Perm.suppliersView,
    9: Perm.settingsView,
    10: Perm.usersManage,
    // Audit & Advisory: Super Admin (owner) only — same rule as Users.
    11: Perm.usersManage,
  };

  bool canOpenNav(int index) {
    final p = navPermission[index];
    if (p == null) return true;
    if (p == Perm.usersManage) return isSuperAdmin;
    return can(p);
  }

  int firstAllowedNav() {
    for (var i = 0; i <= 10; i++) {
      if (canOpenNav(i)) return i;
    }
    return 0;
  }

  // ── First user (the owner) ────────────────────────────────────────────────

  /// Creates the Super Admin. Returns the one-time recovery code.
  Future<String> createOwner({
    required String name,
    required String username,
    required String password,
  }) async {
    final uname = PasswordService.normalizeUsername(username);
    final salt = PasswordService.newSalt();
    final recoveryCode = PasswordService.newRecoveryCode();
    final recSalt = PasswordService.newSalt();
    final now = DateTime.now();
    final user = AppUser(
      id: newId(),
      name: name.trim(),
      username: uname,
      role: UserRole.superAdmin,
      passwordSalt: salt,
      passwordHash: PasswordService.hash(password, salt),
      permissions: Perm.allKeys,
      recoverySalt: recSalt,
      recoveryHash: PasswordService.hashRecovery(recoveryCode, recSalt),
      createdAt: now,
      updatedAt: now,
    );
    await _dao.insert(user);
    hasUsers.value = true;
    return recoveryCode;
  }

  /// Logs a freshly created owner in (after they saved the recovery code).
  Future<void> startSessionFor(String username) async {
    final u = await _dao.getByUsername(username);
    if (u != null) _openSession(u);
  }

  // ── Login / logout ────────────────────────────────────────────────────────

  /// [remember] = keep the username on this PC so the next login form is
  /// filled (until logout). The password is never kept.
  Future<LoginResult> login(String username, String password,
      {bool remember = false}) async {
    final now = DateTime.now();
    if (_lockedUntil != null && now.isBefore(_lockedUntil!)) {
      final s = _lockedUntil!.difference(now).inSeconds + 1;
      return LoginResult.fail('Too many wrong tries. Wait $s seconds.');
    }

    final uname = PasswordService.normalizeUsername(username);
    if (uname.isEmpty || password.isEmpty) {
      return const LoginResult.fail('Enter your username and password.');
    }

    final u = await _dao.getByUsername(uname);
    if (u == null ||
        !PasswordService.verify(password, u.passwordSalt, u.passwordHash)) {
      _failed++;
      if (_failed >= _maxTries) {
        _failed = 0;
        _lockedUntil = DateTime.now().add(_lockFor);
        return const LoginResult.fail(
            'Too many wrong tries. Please wait 30 seconds.');
      }
      return const LoginResult.fail('Wrong username or password.');
    }
    if (!u.isActive) {
      return const LoginResult.fail(
          'This account is switched off. Ask the Super Admin.');
    }

    _failed = 0;
    _lockedUntil = null;
    await _dao.touchLastLogin(u.id);
    if (remember) {
      await RememberUserService.save(uname);
    } else {
      await RememberUserService.clear();
    }
    _openSession(u.copyWith(lastLogin: DateTime.now()));
    return const LoginResult.ok();
  }

  void _openSession(AppUser u) {
    currentUser.value = u;
    hasUsers.value = true;
  }

  void logout() {
    RememberUserService.clear(); // logging out forgets the username
    currentUser.value = null;
    users.clear();
    try {
      Get.find<DashboardController>().setNavIndex(0);
    } catch (_) {}
  }

  // ── Forgot password (recovery code) ───────────────────────────────────────

  /// Resets the Super Admin password with the recovery code.
  /// Returns the NEW recovery code, or throws a readable message.
  Future<String> recoverWithCode(String code, String newPassword) async {
    final pErr = PasswordService.validatePassword(newPassword);
    if (pErr != null) throw pErr;
    if (_lockedUntil != null && DateTime.now().isBefore(_lockedUntil!)) {
      throw 'Too many wrong tries. Please wait a little.';
    }
    for (final u in await _dao.getSuperAdmins()) {
      if (PasswordService.verifyRecovery(code, u.recoverySalt, u.recoveryHash)) {
        final salt = PasswordService.newSalt();
        final newCode = PasswordService.newRecoveryCode();
        final recSalt = PasswordService.newSalt();
        await _dao.update(u.copyWith(
          passwordSalt: salt,
          passwordHash: PasswordService.hash(newPassword, salt),
          recoverySalt: recSalt,
          recoveryHash: PasswordService.hashRecovery(newCode, recSalt),
          isActive: true,
        ));
        _failed = 0;
        return newCode;
      }
    }
    _failed++;
    if (_failed >= _maxTries) {
      _failed = 0;
      _lockedUntil = DateTime.now().add(_lockFor);
    }
    throw 'That recovery code is not correct.';
  }

  // ── Own password ──────────────────────────────────────────────────────────

  Future<String?> changeOwnPassword(String oldPass, String newPass) async {
    final me = currentUser.value;
    if (me == null) return 'Not logged in';
    final fresh = await _dao.getById(me.id);
    if (fresh == null ||
        !PasswordService.verify(oldPass, fresh.passwordSalt, fresh.passwordHash)) {
      return 'Your current password is wrong.';
    }
    final err = PasswordService.validatePassword(newPass);
    if (err != null) return err;
    final salt = PasswordService.newSalt();
    final updated = fresh.copyWith(
        passwordSalt: salt, passwordHash: PasswordService.hash(newPass, salt));
    await _dao.update(updated);
    currentUser.value = updated;
    return null;
  }

  // ── User management (Super Admin) ─────────────────────────────────────────

  Future<void> loadUsers() async {
    users.assignAll(await _dao.getAll());
  }

  /// null = saved, otherwise the reason it was refused.
  Future<String?> saveUser({
    AppUser? existing,
    required String name,
    required String username,
    required UserRole role,
    required Set<String> permissions,
    String? password,
  }) async {
    if (!isSuperAdmin) return 'Only the Super Admin can manage users.';
    if (name.trim().isEmpty) return 'Enter the name.';
    final uErr = PasswordService.validateUsername(username);
    if (uErr != null) return uErr;
    final uname = PasswordService.normalizeUsername(username);
    if (!await _dao.usernameFree(uname, exceptId: existing?.id)) {
      return 'The username "$uname" is already used.';
    }
    if (role == UserRole.superAdmin && existing?.isSuperAdmin != true) {
      return 'There is only one Super Admin (the owner).';
    }

    if (existing == null) {
      final pErr = PasswordService.validatePassword(password ?? '');
      if (pErr != null) return pErr;
      final salt = PasswordService.newSalt();
      final now = DateTime.now();
      await _dao.insert(AppUser(
        id: newId(),
        name: name.trim(),
        username: uname,
        role: role,
        passwordSalt: salt,
        passwordHash: PasswordService.hash(password!, salt),
        permissions: permissions..remove(Perm.usersManage),
        createdAt: now,
        updatedAt: now,
      ));
    } else {
      final isOwner = existing.isSuperAdmin;
      await _dao.update(existing.copyWith(
        name: name.trim(),
        username: uname,
        role: isOwner ? UserRole.superAdmin : role,
        permissions: isOwner ? Perm.allKeys : (permissions..remove(Perm.usersManage)),
      ));
      if (existing.id == currentUser.value?.id) {
        currentUser.value = await _dao.getById(existing.id);
      }
    }
    await loadUsers();
    return null;
  }

  Future<String?> resetPassword(AppUser u, String newPass) async {
    if (!isSuperAdmin) return 'Only the Super Admin can do this.';
    final err = PasswordService.validatePassword(newPass);
    if (err != null) return err;
    final salt = PasswordService.newSalt();
    await _dao.update(u.copyWith(
        passwordSalt: salt, passwordHash: PasswordService.hash(newPass, salt)));
    await loadUsers();
    return null;
  }

  Future<String?> setActive(AppUser u, bool active) async {
    if (!isSuperAdmin) return 'Only the Super Admin can do this.';
    if (u.isSuperAdmin && !active) {
      return 'The Super Admin account cannot be switched off.';
    }
    if (u.id == currentUser.value?.id && !active) {
      return 'You cannot switch off your own account.';
    }
    await _dao.update(u.copyWith(isActive: active));
    await loadUsers();
    return null;
  }

  Future<String?> deleteUser(AppUser u) async {
    if (!isSuperAdmin) return 'Only the Super Admin can do this.';
    if (u.isSuperAdmin) return 'The Super Admin account cannot be deleted.';
    if (u.id == currentUser.value?.id) return 'You cannot delete yourself.';
    await _dao.delete(u.id);
    await loadUsers();
    return null;
  }
}
