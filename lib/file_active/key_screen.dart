// lib/file_active/key_screen.dart
//
// Shown when the free trial / a plan has run out. Three plans (3 months,
// 6 months, 1 year) — each has its own key that Mellitron Tech generates.
// The key itself says which plan it is; typing it highlights the matching
// card. Verification is 100% offline.

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:posora/src/theme/ai_app_theme.dart';
import 'license_key_algo.dart';
import 'license_models.dart';
import 'license_router.dart';
import 'license_service.dart';

class KeyScreen extends StatefulWidget {
  final Widget nextScreen;
  const KeyScreen({super.key, required this.nextScreen});

  @override
  State<KeyScreen> createState() => _KeyScreenState();
}

class _KeyScreenState extends State<KeyScreen> {
  final _keyCtrl = TextEditingController();
  bool _checking = false;
  String? _error;
  LicensePlan? _detected;

  @override
  void dispose() {
    _keyCtrl.dispose();
    super.dispose();
  }

  Future<void> _activate() async {
    if (_keyCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Enter the key Mellitron Tech sent you.');
      return;
    }
    setState(() {
      _checking = true;
      _error = null;
    });
    final res = await LicenseService.instance.activateWithKey(_keyCtrl.text);
    if (!mounted) return;
    setState(() => _checking = false);

    switch (res.outcome) {
      case KeyOutcome.success:
        navigateToResolved(
            context, LicenseService.instance.cached!, widget.nextScreen);
        return;
      case KeyOutcome.alreadyUsed:
        setState(() =>
            _error = 'This key has already been used on this computer. Contact '
                'Mellitron Tech for a new key.');
        return;
      case KeyOutcome.clockProblem:
        setState(() => _error =
            'Your computer\'s date/time looks wrong. Fix it and restart Posora.');
        return;
      case KeyOutcome.invalid:
        setState(() => _error =
            'That key isn\'t valid for this store. Check it, and make sure '
            'it was made for the Store ID shown above.');
        return;
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = LicenseService.instance.cached;
    final storeId = s?.installId ?? '';
    return Scaffold(
      backgroundColor: C.bg,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
            child: Column(children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                    color: AppColors.orange.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(14)),
                child: const Icon(Icons.lock_clock_rounded,
                    color: AppColors.orange, size: 28),
              ),
              const SizedBox(height: 16),
              Text(
                  s?.isTrial == true
                      ? 'Free Trial Ended'
                      : 'Subscription Expired',
                  style: TextStyle(
                      color: C.text,
                      fontSize: 20,
                      fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text(
                  'Choose a plan and send your Store ID to Mellitron Tech. '
                  'You will get a key made only for your store — enter it '
                  'below. Your data is safe.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: C.textSub, fontSize: 13)),
              const SizedBox(height: 20),

              // ── Store ID — send this to Mellitron Tech to get a key ──
              if (storeId.isNotEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 12),
                  margin: const EdgeInsets.only(bottom: 20),
                  decoration: BoxDecoration(
                      color: C.card,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: C.cardBorder)),
                  child: Row(children: [
                    Icon(Icons.storefront_rounded,
                        size: 18, color: C.textMuted),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Your Store ID',
                                style: TextStyle(
                                    color: C.textMuted, fontSize: 11)),
                            const SizedBox(height: 2),
                            SelectableText(storeId,
                                style: TextStyle(
                                    color: C.text,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.5,
                                    fontFamily: 'monospace')),
                          ]),
                    ),
                    TextButton.icon(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: storeId));
                        ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text('Store ID copied'),
                                duration: Duration(seconds: 2)));
                      },
                      icon: const Icon(Icons.copy_rounded, size: 15),
                      label: const Text('Copy'),
                    ),
                  ]),
                ),

              // ── Plans ──────────────────────────────────────────────
              Row(children: [
                for (final p in LicensePlan.values) ...[
                  Expanded(
                      child: _PlanCard(plan: p, highlighted: _detected == p)),
                  if (p != LicensePlan.values.last) const SizedBox(width: 10),
                ],
              ]),
              const SizedBox(height: 20),

              TextField(
                controller: _keyCtrl,
                textAlign: TextAlign.center,
                textCapitalization: TextCapitalization.characters,
                onChanged: (v) => setState(() {
                  _error = null;
                  _detected = LicenseKeyAlgo.parse(v,
                          storeId:
                              LicenseService.instance.cached?.installId ?? '')
                      ?.plan;
                }),
                onSubmitted: (_) => _checking ? null : _activate(),
                style: TextStyle(
                    color: C.text,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.5,
                    fontFamily: 'monospace'),
                decoration: InputDecoration(
                  hintText: '3M-261223-4821-XXXXXXXX',
                  hintStyle: TextStyle(
                      color: C.textMuted,
                      fontSize: 15,
                      fontFamily: 'monospace'),
                  filled: true,
                  fillColor: C.card,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(color: C.cardBorder)),
                  enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(color: C.cardBorder)),
                  focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(
                          color: AppColors.primary, width: 1.5)),
                ),
              ),
              if (_detected != null) ...[
                const SizedBox(height: 8),
                Text('${_detected!.label} key detected',
                    style: const TextStyle(
                        color: AppColors.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600)),
              ],
              const SizedBox(height: 14),
              if (_error != null) ...[
                Text(_error!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.red, fontSize: 12)),
                const SizedBox(height: 12),
              ],
              GestureDetector(
                onTap: _checking ? null : _activate,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  decoration: BoxDecoration(
                      color: _checking ? C.cardBorder : AppColors.primary,
                      borderRadius: BorderRadius.circular(10)),
                  child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.check_circle_rounded,
                            size: 16, color: Colors.white),
                        const SizedBox(width: 8),
                        Text(_checking ? 'Checking…' : 'Activate',
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w700)),
                      ]),
                ),
              ),
              const SizedBox(height: 18),
              Text('Need a key? Contact Mellitron Tech  ·  +92 344 2324952',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: C.textMuted, fontSize: 11)),

              if (kDebugMode) ...[
                const SizedBox(height: 24),
                GestureDetector(
                  onTap: () async {
                    await LicenseService.instance.debugReset();
                    final state = await LicenseService.instance.load();
                    if (!mounted) return;
                    navigateToResolved(context, state, widget.nextScreen);
                  },
                  child: Text('⚙ Reset License (debug only)',
                      style: TextStyle(
                          color: C.textMuted,
                          fontSize: 10,
                          decoration: TextDecoration.underline)),
                ),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  final LicensePlan plan;
  final bool highlighted;
  _PlanCard({required this.plan, required this.highlighted});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
      decoration: BoxDecoration(
        color: highlighted ? AppColors.primary.withOpacity(0.10) : C.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: highlighted ? AppColors.primary : C.cardBorder,
            width: highlighted ? 1.5 : 1),
      ),
      child: Column(children: [
        Text(plan.code,
            style: TextStyle(
                color: highlighted ? AppColors.primary : C.text,
                fontSize: 22,
                fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(plan.label,
            style: TextStyle(
                color: C.text, fontSize: 13, fontWeight: FontWeight.w700)),
        const SizedBox(height: 2),
        Text('${plan.days} days',
            style: TextStyle(color: C.textMuted, fontSize: 11)),
      ]),
    );
  }
}
