// lib/src/views/auth/change_password_dialog.dart
// Any logged-in user can change their own password.

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:posora/src/controllers/auth/auth_controller.dart';
import 'package:posora/src/theme/ai_app_theme.dart';
import 'package:posora/src/views/stock/stock_ui.dart';

class ChangePasswordDialog extends StatefulWidget {
  const ChangePasswordDialog({super.key});

  @override
  State<ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<ChangePasswordDialog> {
  final _old = TextEditingController();
  final _new = TextEditingController();
  final _new2 = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _old.dispose();
    _new.dispose();
    _new2.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_new.text != _new2.text) {
      setState(() => _error = 'The two new passwords are not the same.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    await Future<void>.delayed(const Duration(milliseconds: 30));
    final err =
        await AuthController.to.changeOwnPassword(_old.text, _new.text);
    if (!mounted) return;
    if (err == null) {
      Get.back();
      Get.snackbar('✅ Done', 'Your password was changed',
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
                Text('Change my password',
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
                  controller: _old,
                  autofocus: true,
                  obscureText: true,
                  style: TextStyle(color: C.text, fontSize: 13),
                  decoration: sDeco(hint: 'Current password'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _new,
                  obscureText: true,
                  style: TextStyle(color: C.text, fontSize: 13),
                  decoration: sDeco(hint: 'New password (6+ characters)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _new2,
                  obscureText: true,
                  onSubmitted: (_) => _save(),
                  style: TextStyle(color: C.text, fontSize: 13),
                  decoration: sDeco(hint: 'Repeat the new password'),
                ),
                const SizedBox(height: 16),
                Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                  sButton('Cancel', () => Get.back()),
                  const SizedBox(width: 10),
                  sButton('Change', _save, primary: true, busy: _busy),
                ]),
              ]),
        ),
      ),
    );
  }
}
