// lib/src/views/auth/create_owner_screen.dart
//
// Shown once, the first time Posora opens with no users:
//   step 1 — create the Super Admin (the owner)
//   step 2 — show the one-time RECOVERY CODE (for a forgotten password)

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import 'package:posora/src/controllers/auth/auth_controller.dart';
import 'package:posora/src/controllers/settings_controller.dart';
import 'package:posora/src/services/password_service.dart';
import 'package:posora/src/theme/ai_app_theme.dart';
import 'package:posora/src/views/auth/auth_widgets.dart';

class CreateOwnerScreen extends StatefulWidget {
  const CreateOwnerScreen({super.key});

  @override
  State<CreateOwnerScreen> createState() => _CreateOwnerScreenState();
}

class _CreateOwnerScreenState extends State<CreateOwnerScreen> {
  final _name = TextEditingController();
  final _user = TextEditingController(text: 'admin');
  final _pass = TextEditingController();
  final _pass2 = TextEditingController();
  final _nameFocus = FocusNode();
  final _userFocus = FocusNode();
  final _passFocus = FocusNode();
  final _pass2Focus = FocusNode();

  bool _showPass = false;
  bool _busy = false;
  String? _error;

  String? _recoveryCode; // set after the account is created
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    // The owner name from the setup wizard is a good default.
    final owner = Get.find<SettingsController>().ownerName.value;
    if (owner.trim().isNotEmpty) _name.text = owner.trim();
  }

  @override
  void dispose() {
    for (final c in [_name, _user, _pass, _pass2]) {
      c.dispose();
    }
    for (final f in [_nameFocus, _userFocus, _passFocus, _pass2Focus]) {
      f.dispose();
    }
    super.dispose();
  }

  Future<void> _create() async {
    setState(() => _error = null);
    if (_name.text.trim().isEmpty) {
      setState(() => _error = 'Enter your name.');
      return;
    }
    final uErr = PasswordService.validateUsername(_user.text);
    if (uErr != null) {
      setState(() => _error = uErr);
      return;
    }
    final pErr = PasswordService.validatePassword(_pass.text);
    if (pErr != null) {
      setState(() => _error = pErr);
      return;
    }
    if (_pass.text != _pass2.text) {
      setState(() => _error = 'The two passwords are not the same.');
      return;
    }
    setState(() => _busy = true);
    try {
      final code = await AuthController.to.createOwner(
          name: _name.text, username: _user.text, password: _pass.text);
      if (!mounted) return;
      setState(() {
        _recoveryCode = code;
        _busy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not create the account: $e';
        _busy = false;
      });
    }
  }

  Future<void> _continue() async {
    await AuthController.to.startSessionFor(_user.text);
  }

  @override
  Widget build(BuildContext context) {
    if (_recoveryCode != null) return _codeStep();

    return AuthFrame(
      title: 'Create the Super Admin',
      subtitle:
          'This is the owner account. It can add users and choose what each one is allowed to do.',
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        authError(_error),
        TextField(
          controller: _name,
          focusNode: _nameFocus,
          autofocus: true,
          textInputAction: TextInputAction.next,
          onSubmitted: (_) => _userFocus.requestFocus(),
          style: TextStyle(color: C.text),
          decoration: authDeco('Your name', icon: Icons.person_rounded),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _user,
          focusNode: _userFocus,
          textInputAction: TextInputAction.next,
          onSubmitted: (_) => _passFocus.requestFocus(),
          style: TextStyle(color: C.text),
          decoration: authDeco('Username',
              icon: Icons.alternate_email_rounded,
              hint: 'letters and numbers, no spaces'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _pass,
          focusNode: _passFocus,
          obscureText: !_showPass,
          textInputAction: TextInputAction.next,
          onSubmitted: (_) => _pass2Focus.requestFocus(),
          style: TextStyle(color: C.text),
          decoration: authDeco('Password (6+ characters)',
              icon: Icons.lock_rounded,
              suffix: IconButton(
                icon: Icon(
                    _showPass
                        ? Icons.visibility_off_rounded
                        : Icons.visibility_rounded,
                    size: 18,
                    color: C.textSub),
                onPressed: () => setState(() => _showPass = !_showPass),
              )),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _pass2,
          focusNode: _pass2Focus,
          obscureText: !_showPass,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _create(),
          style: TextStyle(color: C.text),
          decoration: authDeco('Repeat the password',
              icon: Icons.lock_outline_rounded),
        ),
        const SizedBox(height: 20),
        authPrimaryButton('Create account', _create, busy: _busy),
      ]),
    );
  }

  Widget _codeStep() {
    final code = _recoveryCode!;
    return AuthFrame(
      title: 'Save your recovery code',
      subtitle:
          'If you ever forget the password, this code is the ONLY way back in. '
          'Write it on paper and keep it safe. It is shown only now.',
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 18),
          decoration: BoxDecoration(
            color: C.bg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.orange.withOpacity(0.6)),
          ),
          child: Center(
            child: SelectableText(code,
                style: TextStyle(
                    color: C.text,
                    fontSize: 22,
                    letterSpacing: 2,
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w800)),
          ),
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: code));
              Get.snackbar('Copied', 'Recovery code copied',
                  backgroundColor: C.card,
                  colorText: C.text,
                  duration: const Duration(seconds: 1));
            },
            icon: const Icon(Icons.copy_rounded, size: 16),
            label: const Text('Copy'),
          ),
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          activeColor: AppColors.primary,
          value: _saved,
          onChanged: (v) => setState(() => _saved = v ?? false),
          title: Text('I have written the code down',
              style: TextStyle(color: C.text, fontSize: 13)),
        ),
        const SizedBox(height: 12),
        authPrimaryButton('Continue', _saved ? _continue : null),
      ]),
    );
  }
}
