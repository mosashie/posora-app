// lib/src/views/auth/login_screen.dart
// Username + password. "Forgot password?" resets the Super Admin password
// with the recovery code that was shown when the owner account was created.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import 'package:posora/src/controllers/auth/auth_controller.dart';
import 'package:posora/src/services/remember_user_service.dart';
import 'package:posora/src/theme/ai_app_theme.dart';
import 'package:posora/src/views/auth/auth_widgets.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _user = TextEditingController();
  final _pass = TextEditingController();
  final _passFocus = FocusNode();
  bool _show = false;
  bool _busy = false;
  bool _remember = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    // A username saved on this PC fills the form: only the password is left.
    RememberUserService.load().then((name) {
      if (!mounted || name.isEmpty) return;
      _user.text = name;
      _passFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    _user.dispose();
    _pass.dispose();
    _passFocus.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    // Let the "Please wait…" paint before the (deliberately slow) hash runs.
    await Future<void>.delayed(const Duration(milliseconds: 30));
    final r = await AuthController.to
        .login(_user.text, _pass.text, remember: _remember);
    if (!mounted) return;
    if (r.ok) return; // AuthGate swaps to the app by itself
    setState(() {
      _busy = false;
      _error = r.error;
      _pass.clear();
    });
    _passFocus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    return AuthFrame(
      title: 'Log in',
      subtitle: 'Enter your username and password.',
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        authError(_error),
        TextField(
          controller: _user,
          autofocus: true,
          textInputAction: TextInputAction.next,
          onSubmitted: (_) => _passFocus.requestFocus(),
          style: TextStyle(color: C.text),
          decoration: authDeco('Username', icon: Icons.alternate_email_rounded),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _pass,
          focusNode: _passFocus,
          obscureText: !_show,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _login(),
          style: TextStyle(color: C.text),
          decoration: authDeco('Password',
              icon: Icons.lock_rounded,
              suffix: IconButton(
                icon: Icon(
                    _show
                        ? Icons.visibility_off_rounded
                        : Icons.visibility_rounded,
                    size: 18,
                    color: C.textSub),
                onPressed: () => setState(() => _show = !_show),
              )),
        ),
        const SizedBox(height: 6),
        InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: () => setState(() => _remember = !_remember),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(children: [
              SizedBox(
                width: 22,
                height: 22,
                child: Checkbox(
                    value: _remember,
                    visualDensity: VisualDensity.compact,
                    onChanged: (v) => setState(() => _remember = v ?? false)),
              ),
              const SizedBox(width: 8),
              Text('Remember me on this PC',
                  style: TextStyle(color: C.textSub, fontSize: 12.5)),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        authPrimaryButton('Log in', _login, busy: _busy),
        const SizedBox(height: 10),
        Center(
          child: TextButton(
            onPressed: () => Get.dialog(const _RecoverDialog()),
            child: Text('Forgot password?',
                style: TextStyle(color: C.textSub, fontSize: 12.5)),
          ),
        ),
      ]),
    );
  }
}

// ─── Forgot password ─────────────────────────────────────────────────────────

class _RecoverDialog extends StatefulWidget {
  const _RecoverDialog();

  @override
  State<_RecoverDialog> createState() => _RecoverDialogState();
}

class _RecoverDialogState extends State<_RecoverDialog> {
  final _code = TextEditingController();
  final _pass = TextEditingController();
  final _pass2 = TextEditingController();
  bool _busy = false;
  String? _error;
  String? _newCode;

  @override
  void dispose() {
    _code.dispose();
    _pass.dispose();
    _pass2.dispose();
    super.dispose();
  }

  Future<void> _reset() async {
    if (_pass.text != _pass2.text) {
      setState(() => _error = 'The two passwords are not the same.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    await Future<void>.delayed(const Duration(milliseconds: 30));
    try {
      final code =
          await AuthController.to.recoverWithCode(_code.text, _pass.text);
      if (!mounted) return;
      setState(() {
        _newCode = code;
        _busy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: C.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: _newCode != null ? _done() : _form(),
        ),
      ),
    );
  }

  Widget _form() => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Reset the Super Admin password',
                style: TextStyle(
                    color: C.text, fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(
                'Type the recovery code you saved when the owner account was created.',
                style: TextStyle(color: C.textSub, fontSize: 12.5)),
            const SizedBox(height: 16),
            authError(_error),
            TextField(
              controller: _code,
              autofocus: true,
              textCapitalization: TextCapitalization.characters,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9\- ]')),
              ],
              style: TextStyle(color: C.text, fontFamily: 'monospace'),
              decoration: authDeco('Recovery code',
                  icon: Icons.key_rounded, hint: 'XXXX-XXXX-XXXX-XXXX'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _pass,
              obscureText: true,
              style: TextStyle(color: C.text),
              decoration: authDeco('New password (6+ characters)',
                  icon: Icons.lock_rounded),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _pass2,
              obscureText: true,
              onSubmitted: (_) => _reset(),
              style: TextStyle(color: C.text),
              decoration: authDeco('Repeat the new password',
                  icon: Icons.lock_outline_rounded),
            ),
            const SizedBox(height: 18),
            Row(children: [
              Expanded(
                child: TextButton(
                    onPressed: () => Get.back(),
                    child: Text('Cancel', style: TextStyle(color: C.textSub))),
              ),
              const SizedBox(width: 8),
              Expanded(
                  flex: 2,
                  child:
                      authPrimaryButton('Reset password', _reset, busy: _busy)),
            ]),
          ]);

  Widget _done() => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.check_circle_rounded,
                color: AppColors.green, size: 34),
            const SizedBox(height: 10),
            Text('Password changed',
                style: TextStyle(
                    color: C.text, fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(
                'The old recovery code no longer works. Write down this NEW one:',
                style: TextStyle(color: C.textSub, fontSize: 12.5)),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 16),
              decoration: BoxDecoration(
                color: C.bg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.orange.withOpacity(0.6)),
              ),
              child: Center(
                child: SelectableText(_newCode!,
                    style: TextStyle(
                        color: C.text,
                        fontSize: 20,
                        letterSpacing: 2,
                        fontFamily: 'monospace',
                        fontWeight: FontWeight.w800)),
              ),
            ),
            const SizedBox(height: 16),
            authPrimaryButton('Back to login', () => Get.back()),
          ]);
}
