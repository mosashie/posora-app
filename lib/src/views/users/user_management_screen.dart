// lib/src/views/users/user_management_screen.dart
//
// Super Admin only: add staff, choose their role, switch single permissions
// on / off, reset passwords, switch accounts off, delete.

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:posora/src/controllers/auth/auth_controller.dart';
import 'package:posora/src/models/user_model.dart';
import 'package:posora/src/theme/ai_app_theme.dart';
import 'package:posora/src/views/stock/stock_ui.dart';
import 'package:posora/src/views/users/user_details_screen.dart';

class UserManagementScreen extends StatefulWidget {
  const UserManagementScreen({super.key});

  @override
  State<UserManagementScreen> createState() => _UserManagementScreenState();
}

class _UserManagementScreenState extends State<UserManagementScreen> {
  final auth = AuthController.to;

  @override
  void initState() {
    super.initState();
    auth.loadUsers();
  }

  void _toast(String? error, String ok) {
    if (error == null) {
      Get.snackbar('✅ Done', ok,
          backgroundColor: const Color(0xFF0D2E1F),
          colorText: AppColors.green,
          duration: const Duration(seconds: 2));
    } else {
      Get.snackbar('Not done', error,
          backgroundColor: C.card,
          colorText: AppColors.red,
          duration: const Duration(seconds: 4));
    }
  }

  Future<void> _confirmDelete(AppUser u) async {
    final yes = await Get.dialog<bool>(AlertDialog(
      backgroundColor: C.card,
      title: Text('Delete ${u.name}?', style: TextStyle(color: C.text)),
      content: Text(
          'The account is removed for good. Their past sales stay in the '
          'history with their name. To keep the account but stop them '
          'logging in, switch it off instead.',
          style: TextStyle(color: C.textSub)),
      actions: [
        TextButton(
            onPressed: () => Get.back(result: false),
            child: const Text('Keep')),
        TextButton(
            onPressed: () => Get.back(result: true),
            child:
                const Text('Delete', style: TextStyle(color: AppColors.red))),
      ],
    ));
    if (yes == true) _toast(await auth.deleteUser(u), '${u.name} deleted');
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (!auth.isSuperAdmin) {
        return Center(
            child: Text('Only the Super Admin can manage users.',
                style: TextStyle(color: C.textSub)));
      }
      final list = auth.users.toList();
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 12),
          child: Row(children: [
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Users',
                        style: TextStyle(
                            color: C.text,
                            fontSize: 22,
                            fontWeight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    Text(
                        'Add your staff and choose exactly what each person can do.',
                        style: TextStyle(color: C.textSub, fontSize: 13)),
                  ]),
            ),
            sButton('Add user', () async {
              await Get.dialog(const _UserFormDialog());
            }, icon: Icons.person_add_rounded, primary: true),
          ]),
        ),
        Divider(height: 1, color: C.cardBorder),
        Expanded(
          child: list.isEmpty
              ? Center(
                  child: Text('Loading…',
                      style: TextStyle(color: C.textSub)))
              : ListView.separated(
                  padding: const EdgeInsets.all(20),
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, i) => _row(list[i]),
                ),
        ),
      ]);
    });
  }

  Widget _row(AppUser u) {
    final isMe = u.id == auth.currentUser.value?.id;
    final count = u.isSuperAdmin ? Perm.all.length : u.permissions.length;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: C.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: C.cardBorder),
      ),
      child: Row(children: [
        CircleAvatar(
          radius: 20,
          backgroundColor: u.role.color.withOpacity(0.15),
          child: Text(u.initials,
              style: TextStyle(
                  color: u.role.color,
                  fontWeight: FontWeight.w800,
                  fontSize: 13)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(
                child: Text(u.name,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: C.text,
                        fontSize: 14,
                        fontWeight: FontWeight.w700)),
              ),
              if (isMe) ...[
                const SizedBox(width: 8),
                Text('(you)',
                    style: TextStyle(color: C.textMuted, fontSize: 12)),
              ],
              const SizedBox(width: 10),
              _pill(u.role.label, u.role.color),
              if (!u.isActive) ...[
                const SizedBox(width: 6),
                _pill('Switched off', AppColors.red),
              ],
            ]),
            const SizedBox(height: 3),
            Text(
                '@${u.username} · $count permissions · '
                '${u.lastLogin == null ? 'never logged in' : 'last login ${_ago(u.lastLogin!)}'}',
                style: TextStyle(color: C.textSub, fontSize: 12)),
          ]),
        ),
        const SizedBox(width: 8),
        _iconBtn(Icons.bar_chart_rounded, 'Sales details',
            () => Get.to(() => UserDetailsScreen(user: u))),
        _iconBtn(Icons.edit_rounded, 'Edit / permissions',
            () => Get.dialog(_UserFormDialog(existing: u))),
        _iconBtn(Icons.key_rounded, 'Reset password',
            () => Get.dialog(_ResetPasswordDialog(user: u))),
        if (!u.isSuperAdmin) ...[
          _iconBtn(
              u.isActive
                  ? Icons.pause_circle_outline_rounded
                  : Icons.play_circle_outline_rounded,
              u.isActive ? 'Switch off' : 'Switch on', () async {
            _toast(await auth.setActive(u, !u.isActive),
                u.isActive ? '${u.name} switched off' : '${u.name} switched on');
          }),
          _iconBtn(Icons.delete_outline_rounded, 'Delete',
              () => _confirmDelete(u),
              color: AppColors.red),
        ],
      ]),
    );
  }

  Widget _pill(String t, Color c) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
            color: c.withOpacity(0.12),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: c.withOpacity(0.35))),
        child: Text(t,
            style:
                TextStyle(color: c, fontSize: 10.5, fontWeight: FontWeight.w700)),
      );

  Widget _iconBtn(IconData i, String tip, VoidCallback onTap,
          {Color? color}) =>
      IconButton(
        tooltip: tip,
        onPressed: onTap,
        icon: Icon(i, size: 19, color: color ?? C.textSub),
      );

  static String _ago(DateTime d) {
    final diff = DateTime.now().difference(d);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inHours < 1) return '${diff.inMinutes} min ago';
    if (diff.inDays < 1) return '${diff.inHours} h ago';
    if (diff.inDays < 30) return '${diff.inDays} days ago';
    return '${d.day}/${d.month}/${d.year}';
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Add / edit user
// ─────────────────────────────────────────────────────────────────────────────

class _UserFormDialog extends StatefulWidget {
  final AppUser? existing;
  const _UserFormDialog({this.existing});

  @override
  State<_UserFormDialog> createState() => _UserFormDialogState();
}

class _UserFormDialogState extends State<_UserFormDialog> {
  final auth = AuthController.to;
  late final TextEditingController _name;
  late final TextEditingController _user;
  final _pass = TextEditingController();
  late UserRole _role;
  late Set<String> _perms;
  bool _busy = false;
  String? _error;

  bool get _editing => widget.existing != null;
  bool get _isOwner => widget.existing?.isSuperAdmin ?? false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _name = TextEditingController(text: e?.name ?? '');
    _user = TextEditingController(text: e?.username ?? '');
    _role = e?.role ?? UserRole.salesman;
    _perms = e == null
        ? Perm.presetFor(_role)
        : (e.isSuperAdmin ? Perm.allKeys : Set<String>.from(e.permissions));
  }

  @override
  void dispose() {
    _name.dispose();
    _user.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    await Future<void>.delayed(const Duration(milliseconds: 30));
    final err = await auth.saveUser(
      existing: widget.existing,
      name: _name.text,
      username: _user.text,
      role: _role,
      permissions: Set<String>.from(_perms),
      password: _editing ? null : _pass.text,
    );
    if (!mounted) return;
    if (err == null) {
      Get.back();
      Get.snackbar('✅ Saved', _editing ? 'User updated' : 'User added',
          backgroundColor: const Color(0xFF0D2E1F),
          colorText: AppColors.green,
          duration: const Duration(seconds: 2));
    } else {
      setState(() {
        _busy = false;
        _error = err;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final groups = <String, List<PermissionDef>>{};
    for (final p in Perm.all) {
      groups.putIfAbsent(p.group, () => []).add(p);
    }
    final size = MediaQuery.of(context).size;

    return Dialog(
      backgroundColor: C.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints:
            BoxConstraints(maxWidth: 600, maxHeight: size.height * 0.92),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              Expanded(
                child: Text(_editing ? 'Edit user' : 'Add user',
                    style: TextStyle(
                        color: C.text,
                        fontSize: 17,
                        fontWeight: FontWeight.w800)),
              ),
              GestureDetector(
                  onTap: () => Get.back(),
                  child: Icon(Icons.close_rounded, color: C.textSub)),
            ]),
            const SizedBox(height: 14),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_error != null)
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                              color: AppColors.red.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                  color: AppColors.red.withOpacity(0.35))),
                          child: Text(_error!,
                              style: const TextStyle(
                                  color: AppColors.red, fontSize: 12.5)),
                        ),
                      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                sLabel('Full name *'),
                                TextField(
                                  controller: _name,
                                  autofocus: !_editing,
                                  textInputAction: TextInputAction.next,
                                  style: TextStyle(color: C.text, fontSize: 13),
                                  decoration: sDeco(hint: 'e.g. Ali Khan'),
                                ),
                              ]),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                sLabel('Username *'),
                                TextField(
                                  controller: _user,
                                  textInputAction: TextInputAction.next,
                                  style: TextStyle(color: C.text, fontSize: 13),
                                  decoration: sDeco(hint: 'e.g. ali'),
                                ),
                              ]),
                        ),
                      ]),
                      if (!_editing) ...[
                        const SizedBox(height: 12),
                        sLabel('Password * (6+ characters)'),
                        TextField(
                          controller: _pass,
                          obscureText: true,
                          style: TextStyle(color: C.text, fontSize: 13),
                          decoration: sDeco(hint: 'The user can use this to log in'),
                        ),
                      ],
                      const SizedBox(height: 14),
                      sLabel('ROLE'),
                      if (_isOwner)
                        Text(
                            'Super Admin — the owner. Always allowed to do everything.',
                            style: TextStyle(color: C.textSub, fontSize: 12.5))
                      else
                        Wrap(spacing: 8, runSpacing: 8, children: [
                          for (final r in const [
                            UserRole.admin,
                            UserRole.manager,
                            UserRole.salesman
                          ])
                            sChip(r.label, _role == r, () {
                              setState(() {
                                _role = r;
                                _perms = Perm.presetFor(r);
                              });
                            }),
                        ]),
                      if (!_isOwner) ...[
                        const SizedBox(height: 6),
                        Text(
                            'The role fills in a starting list. Tick or untick anything below to fit this person.',
                            style: TextStyle(color: C.textMuted, fontSize: 11)),
                        const SizedBox(height: 14),
                        Row(children: [
                          sLabel('WHAT THIS USER CAN DO'),
                          const Spacer(),
                          GestureDetector(
                            onTap: () => setState(
                                () => _perms = Perm.presetFor(_role)),
                            child: const Text('Reset to role',
                                style: TextStyle(
                                    color: AppColors.primary,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600)),
                          ),
                          const SizedBox(width: 14),
                          GestureDetector(
                            onTap: () => setState(() => _perms = {}),
                            child: Text('Clear all',
                                style: TextStyle(
                                    color: C.textSub,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600)),
                          ),
                        ]),
                        for (final g in groups.entries) ...[
                          Padding(
                            padding: const EdgeInsets.only(top: 8, bottom: 2),
                            child: Text(g.key,
                                style: TextStyle(
                                    color: C.textMuted,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700)),
                          ),
                          for (final p in g.value)
                            CheckboxListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              controlAffinity:
                                  ListTileControlAffinity.leading,
                              activeColor: AppColors.primary,
                              value: _perms.contains(p.key),
                              onChanged: (v) => setState(() {
                                if (v == true) {
                                  _perms.add(p.key);
                                } else {
                                  _perms.remove(p.key);
                                }
                              }),
                              title: Text(p.label,
                                  style: TextStyle(
                                      color: C.text, fontSize: 13)),
                              subtitle: p.hint.isEmpty
                                  ? null
                                  : Text(p.hint,
                                      style: TextStyle(
                                          color: C.textMuted, fontSize: 11)),
                            ),
                        ],
                      ],
                    ]),
              ),
            ),
            const SizedBox(height: 14),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              sButton('Cancel', () => Get.back()),
              const SizedBox(width: 10),
              sButton(_editing ? 'Save changes' : 'Add user', _save,
                  primary: true, busy: _busy),
            ]),
          ]),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Reset someone's password
// ─────────────────────────────────────────────────────────────────────────────

class _ResetPasswordDialog extends StatefulWidget {
  final AppUser user;
  const _ResetPasswordDialog({required this.user});

  @override
  State<_ResetPasswordDialog> createState() => _ResetPasswordDialogState();
}

class _ResetPasswordDialogState extends State<_ResetPasswordDialog> {
  final _pass = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _pass.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    await Future<void>.delayed(const Duration(milliseconds: 30));
    final err =
        await AuthController.to.resetPassword(widget.user, _pass.text);
    if (!mounted) return;
    if (err == null) {
      Get.back();
      Get.snackbar('✅ Done', 'New password set for ${widget.user.name}',
          backgroundColor: const Color(0xFF0D2E1F),
          colorText: AppColors.green,
          duration: const Duration(seconds: 2));
    } else {
      setState(() {
        _busy = false;
        _error = err;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: C.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('New password for ${widget.user.name}',
                    style: TextStyle(
                        color: C.text,
                        fontSize: 16,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 14),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(_error!,
                        style: const TextStyle(
                            color: AppColors.red, fontSize: 12.5)),
                  ),
                TextField(
                  controller: _pass,
                  autofocus: true,
                  obscureText: true,
                  onSubmitted: (_) => _save(),
                  style: TextStyle(color: C.text, fontSize: 13),
                  decoration: sDeco(hint: 'New password (6+ characters)'),
                ),
                const SizedBox(height: 16),
                Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                  sButton('Cancel', () => Get.back()),
                  const SizedBox(width: 10),
                  sButton('Set password', _save, primary: true, busy: _busy),
                ]),
              ]),
        ),
      ),
    );
  }
}
