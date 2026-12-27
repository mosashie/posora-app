// lib/src/views/setup/setup_wizard_screen.dart
//
// Shown ONCE, right after install (and once for shops upgrading from an
// older version, with their details pre-filled).
//   Step 1 — store name, phone, owner, address
//   Step 2 — pick the store type
// Saving goes through SettingsController.completeSetup(), which writes to
// the database and reads it back to be sure it really saved.

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:posora/src/controllers/settings_controller.dart';
import 'package:posora/src/store/store_profile.dart';
import 'package:posora/src/theme/ai_app_theme.dart';
import 'package:posora/src/views/lan/lan_connect_form.dart';

class SetupWizardScreen extends StatefulWidget {
  const SetupWizardScreen({super.key});

  @override
  State<SetupWizardScreen> createState() => _SetupWizardScreenState();
}

class _SetupWizardScreenState extends State<SetupWizardScreen> {
  final _s = Get.find<SettingsController>();

  late final TextEditingController _name;
  late final TextEditingController _phone;
  late final TextEditingController _owner;
  late final TextEditingController _address;

  int _step = 0;
  StoreType? _type;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final n = _s.businessName.value;
    _name = TextEditingController(text: n == 'DukanPOS' ? '' : n);
    _phone = TextEditingController(text: _s.businessPhone.value);
    _owner = TextEditingController(text: _s.ownerName.value);
    _address = TextEditingController(text: _s.businessAddress.value);
    // Shops upgrading from an older version: keep their current type if set.
    if (_s.storeType.value.isNotEmpty) {
      for (final t in StoreType.values) {
        if (t.name == _s.storeType.value) _type = t;
      }
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _owner.dispose();
    _address.dispose();
    super.dispose();
  }

  void _next() {
    if (_name.text.trim().isEmpty) {
      setState(() => _error = 'Please enter your store name.');
      return;
    }
    final digits = _phone.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length < 10) {
      setState(() => _error = 'Please enter a valid phone number.');
      return;
    }
    setState(() {
      _error = null;
      _step = 1;
    });
  }

  Future<void> _finish() async {
    if (_type == null) {
      setState(() => _error = 'Please choose your store type.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final ok = await _s.completeSetup(
      name: _name.text.trim(),
      phone: _phone.text.trim(),
      owner: _owner.text.trim(),
      address: _address.text.trim(),
      type: _type!,
    );
    if (!mounted) return;
    if (!ok) {
      setState(() {
        _saving = false;
        _error = 'Could not save your details. Please try again.';
      });
    }
    // On success SetupGate swaps to the app by itself.
  }

  InputDecoration _dec(String label, String hint) => InputDecoration(
        labelText: label,
        hintText: hint,
        labelStyle: TextStyle(color: C.textSub, fontSize: 13),
        hintStyle: TextStyle(color: C.textMuted, fontSize: 13),
        filled: true,
        fillColor: C.card,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: C.cardBorder)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: C.cardBorder)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide:
                const BorderSide(color: AppColors.primary, width: 1.5)),
      );

  Widget _field(TextEditingController c, String label, String hint,
          {TextInputType? type}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextField(
          controller: c,
          keyboardType: type,
          style: TextStyle(color: C.text, fontSize: 14),
          decoration: _dec(label, hint),
        ),
      );

  Widget _detailsStep() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Tell us about your store',
              style: TextStyle(
                  color: C.text, fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text('This appears on your receipts. You can change it later in Settings.',
              style: TextStyle(color: C.textSub, fontSize: 12)),
          const SizedBox(height: 20),
          _field(_name, 'Store name *', 'e.g. Ali General Store'),
          _field(_phone, 'Phone number *', '03XX XXXXXXX',
              type: TextInputType.phone),
          _field(_owner, 'Owner name (optional)', 'e.g. Ali Khan'),
          _field(_address, 'Address (optional)', 'Shop address for receipts'),
        ],
      );

  Widget _typeStep() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('What kind of store do you run?',
              style: TextStyle(
                  color: C.text, fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(
              'Posora shows the right product fields and options for your store. '
              'Customer credit (kata) is included for every store.',
              style: TextStyle(color: C.textSub, fontSize: 12)),
          const SizedBox(height: 20),
          Wrap(spacing: 12, runSpacing: 12, children: [
            for (final p in StoreProfile.all)
              _TypeCard(
                profile: p,
                selected: _type == p.type,
                onTap: p.available
                    ? () => setState(() {
                          _type = p.type;
                          _error = null;
                        })
                    : null,
              ),
          ]),
        ],
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.bg,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                        color: AppColors.primary.withOpacity(0.14),
                        borderRadius: BorderRadius.circular(12)),
                    child: const Icon(Icons.storefront_rounded,
                        color: AppColors.primary, size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Welcome to Posora',
                              style: TextStyle(
                                  color: C.text,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800)),
                          Text('Step ${_step + 1} of 2',
                              style:
                                  TextStyle(color: C.textMuted, fontSize: 12)),
                        ]),
                  ),
                ]),
                const SizedBox(height: 28),
                if (_step == 0) _detailsStep() else _typeStep(),
                const SizedBox(height: 16),
                if (_step == 0)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => showLanConnectDialog(context),
                      icon: const Icon(Icons.lan_rounded, size: 16),
                      label: const Text(
                          'This is an extra PC — connect it to the shop\'s main PC'),
                    ),
                  ),
                if (_error != null) ...[
                  Text(_error!,
                      style: const TextStyle(
                          color: AppColors.red, fontSize: 12)),
                  const SizedBox(height: 12),
                ],
                Row(children: [
                  if (_step == 1)
                    TextButton(
                      onPressed: _saving
                          ? null
                          : () => setState(() {
                                _step = 0;
                                _error = null;
                              }),
                      child: const Text('Back'),
                    ),
                  const Spacer(),
                  GestureDetector(
                    onTap: _saving ? null : (_step == 0 ? _next : _finish),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 28, vertical: 13),
                      decoration: BoxDecoration(
                          color: _saving ? C.cardBorder : AppColors.primary,
                          borderRadius: BorderRadius.circular(10)),
                      child: Text(
                          _saving
                              ? 'Saving…'
                              : (_step == 0 ? 'Next' : 'Finish setup'),
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w700)),
                    ),
                  ),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TypeCard extends StatelessWidget {
  final StoreProfile profile;
  final bool selected;
  final VoidCallback? onTap;
  _TypeCard({required this.profile, required this.selected, this.onTap});

  @override
  Widget build(BuildContext context) {
    final disabled = onTap == null;
    return Opacity(
      opacity: disabled ? 0.5 : 1,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: 216,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: selected ? AppColors.primary.withOpacity(0.10) : C.card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
                color: selected ? AppColors.primary : C.cardBorder,
                width: selected ? 1.5 : 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Text(profile.emoji, style: const TextStyle(fontSize: 28)),
                const Spacer(),
                if (disabled)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                        color: AppColors.orange.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(6)),
                    child: const Text('Coming soon',
                        style: TextStyle(
                            color: AppColors.orange,
                            fontSize: 10,
                            fontWeight: FontWeight.w700)),
                  )
                else if (selected)
                  const Icon(Icons.check_circle_rounded,
                      color: AppColors.primary, size: 20),
              ]),
              const SizedBox(height: 10),
              Text(profile.label,
                  style: TextStyle(
                      color: C.text, fontSize: 14, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(profile.description,
                  style: TextStyle(color: C.textSub, fontSize: 11.5)),
            ],
          ),
        ),
      ),
    );
  }
}
