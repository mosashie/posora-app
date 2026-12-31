// lib/src/views/settings/price_code_section.dart
//
// Settings → Price Code. The Super Admin gives every digit 0-9 its own letter
// or symbol. The POS then shows each product's cost price (and the cart's
// total cost) written in that code. Nothing else is shown to the customer.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import 'package:posora/src/controllers/auth/auth_controller.dart';
import 'package:posora/src/services/price_code_service.dart';
import 'package:posora/src/theme/ai_app_theme.dart';

class PriceCodeSection extends StatefulWidget {
  const PriceCodeSection({super.key});

  @override
  State<PriceCodeSection> createState() => _PriceCodeSectionState();
}

class _UpperOneChar extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    final runes = newValue.text.toUpperCase().runes.toList();
    if (runes.isEmpty) {
      return const TextEditingValue(
          text: '', selection: TextSelection.collapsed(offset: 0));
    }
    // keep only the newest character typed
    final one = String.fromCharCode(runes.last);
    return TextEditingValue(
        text: one, selection: TextSelection.collapsed(offset: one.length));
  }
}

class _PriceCodeSectionState extends State<PriceCodeSection> {
  final svc = PriceCodeService.instance;
  late final List<TextEditingController> _c;
  final _sample = TextEditingController(text: '1500');
  Worker? _w;

  @override
  void initState() {
    super.initState();
    _c = List.generate(
        10,
        (i) => TextEditingController(
            text: svc.digits.length == 10 ? svc.digits[i] : ''));
    // the key was changed (e.g. from another PC) → show it
    _w = ever(svc.digits, (_) {
      // GetX empties the list for a moment while it replaces it; wait for
      // the full 10 digits before reading them.
      final d = svc.digits;
      if (d.length != 10) return;
      for (var i = 0; i < 10; i++) {
        if (_c[i].text != d[i]) _c[i].text = d[i];
      }
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _w?.dispose();
    for (final c in _c) {
      c.dispose();
    }
    _sample.dispose();
    super.dispose();
  }

  List<String> get _typed => _c.map((c) => c.text.trim()).toList();

  void _toast(String t, String m, {bool ok = true}) => Get.snackbar(t, m,
      backgroundColor: ok ? const Color(0xFF0D2E1F) : const Color(0xFF2A1A1A),
      colorText: ok ? AppColors.green : AppColors.red,
      duration: const Duration(seconds: 3));

  Future<void> _save() async {
    final err = await svc.save(_typed);
    if (err == null) {
      _toast('✅ Price code saved', 'The POS now shows costs in this code');
    } else {
      _toast('Not saved', err, ok: false);
    }
  }

  Future<void> _reset() async {
    await svc.resetToDefault();
    _toast('Price code reset', 'Back to the default key');
  }

  @override
  Widget build(BuildContext context) {
    final isOwner = Get.isRegistered<AuthController>() &&
        AuthController.to.isSuperAdmin;

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
              color: AppColors.orange.withOpacity(0.12),
              borderRadius: BorderRadius.circular(9)),
          child: const Icon(Icons.vpn_key_rounded,
              size: 18, color: AppColors.orange),
        ),
        const SizedBox(width: 12),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Price Code',
              style: TextStyle(
                  color: C.text, fontSize: 16, fontWeight: FontWeight.w800)),
          Text('Show the cost price on the POS in your own private code',
              style: TextStyle(color: C.textSub, fontSize: 12)),
        ]),
      ]),
      const SizedBox(height: 14),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: C.cardBorder),
        ),
        child: isOwner ? _editor() : _locked(),
      ),
    ]);
  }

  Widget _locked() => Row(children: [
        Icon(Icons.lock_rounded, color: C.textMuted, size: 18),
        const SizedBox(width: 10),
        Expanded(
            child: Text('Only the Super Admin can see or change the price code.',
                style: TextStyle(color: C.textSub, fontSize: 12))),
      ]);

  Widget _editor() {
    final preview = PriceCodeService.encodeWith(
        _typed.length == 10 && _typed.every((e) => e.isNotEmpty)
            ? _typed
            : svc.digits,
        double.tryParse(_sample.text.trim()) ?? 0);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Obx(() => Row(children: [
            Expanded(
                child: Text('Show the price code on the POS (off = real cost in quiet gray)',
                    style: TextStyle(
                        color: C.text,
                        fontSize: 13,
                        fontWeight: FontWeight.w600))),
            Switch(
                value: svc.enabled.value,
                activeColor: AppColors.primary,
                onChanged: (v) => svc.setEnabled(v)),
          ])),
      const SizedBox(height: 6),
      Text('Give every digit its own letter or symbol (one character each, '
          'no repeats). Costs are rounded to whole rupees.',
          style: TextStyle(color: C.textSub, fontSize: 12)),
      const SizedBox(height: 14),
      Wrap(
        spacing: 10,
        runSpacing: 10,
        children: List.generate(10, (i) {
          return SizedBox(
            width: 52,
            child: Column(children: [
              Text('$i',
                  style: TextStyle(
                      color: C.textSub,
                      fontSize: 12,
                      fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              TextField(
                controller: _c[i],
                textAlign: TextAlign.center,
                inputFormatters: [_UpperOneChar()],
                onChanged: (_) => setState(() {}),
                style: TextStyle(
                    color: C.text, fontSize: 18, fontWeight: FontWeight.w800),
                decoration: InputDecoration(
                  isDense: true,
                  filled: true,
                  fillColor: C.bg,
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: C.cardBorder)),
                  enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: C.cardBorder)),
                  focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(
                          color: AppColors.primary, width: 1.5)),
                ),
              ),
            ]),
          );
        }),
      ),
      const SizedBox(height: 16),
      Row(children: [
        SizedBox(
          width: 110,
          child: TextField(
            controller: _sample,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChanged: (_) => setState(() {}),
            style: TextStyle(color: C.text, fontSize: 14),
            decoration: InputDecoration(
              isDense: true,
              labelText: 'Try a price',
              labelStyle: TextStyle(color: C.textSub, fontSize: 12),
              filled: true,
              fillColor: C.bg,
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: C.cardBorder)),
              enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: C.cardBorder)),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Icon(Icons.arrow_forward_rounded, color: C.textMuted, size: 18),
        const SizedBox(width: 12),
        Text(preview.isEmpty ? '—' : preview,
            style: const TextStyle(
                color: AppColors.orange,
                fontSize: 24,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.5)),
      ]),
      const SizedBox(height: 16),
      Row(children: [
        ElevatedButton.icon(
          onPressed: _save,
          icon: const Icon(Icons.check_rounded, size: 16),
          label: const Text('Save code'),
          style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              padding:
                  const EdgeInsets.symmetric(horizontal: 18, vertical: 12)),
        ),
        const SizedBox(width: 10),
        TextButton(onPressed: _reset, child: const Text('Reset to default')),
      ]),
    ]);
  }
}
