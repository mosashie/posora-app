// lib/src/views/security/pin_lock_screen.dart
//
// Shown by AppShell whenever pinEnabled is true and this session hasn't
// been unlocked yet. On a correct PIN, sets
// SettingsController.sessionUnlocked = true, which AppShell is already
// watching — so this screen just disappears on its own, no navigation
// needed here.

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:posora/src/controllers/settings_controller.dart';
import 'package:posora/src/theme/ai_app_theme.dart';

class PinLockScreen extends StatefulWidget {
  const PinLockScreen({super.key});

  @override
  State<PinLockScreen> createState() => _PinLockScreenState();
}

class _PinLockScreenState extends State<PinLockScreen> {
  String _entered = '';
  bool _error = false;

  static const _keys = [
    '1', '2', '3', //
    '4', '5', '6', //
    '7', '8', '9', //
    '', '0', '⌫', //
  ];

  void _onKey(String k) {
    if (k.isEmpty) return;
    final ctrl = Get.find<SettingsController>();

    setState(() {
      _error = false;
      if (k == '⌫') {
        if (_entered.isNotEmpty) {
          _entered = _entered.substring(0, _entered.length - 1);
        }
      } else if (_entered.length < 4) {
        _entered += k;
      }
    });

    if (_entered.length == 4) {
      final ok = ctrl.verifyPin(_entered);
      if (ok) {
        ctrl.sessionUnlocked.value = true;
      } else {
        // Small delay so the 4th dot is visible for a beat before clearing
        Future.delayed(const Duration(milliseconds: 150), () {
          if (!mounted) return;
          setState(() {
            _error = true;
            _entered = '';
          });
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.bg,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.12),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(Icons.lock_rounded,
                  color: AppColors.primary, size: 26),
            ),
            const SizedBox(height: 18),
            Text('Enter PIN',
                style: TextStyle(
                    color: C.text, fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text('Enter your 4-digit PIN to continue',
                style: TextStyle(color: C.textSub, fontSize: 12)),
            const SizedBox(height: 22),

            // Dots
            Row(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(4, (i) {
                final filled = i < _entered.length;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  margin: const EdgeInsets.symmetric(horizontal: 7),
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: filled
                        ? (_error ? AppColors.red : AppColors.primary)
                        : Colors.transparent,
                    border: Border.all(
                      color: filled
                          ? (_error ? AppColors.red : AppColors.primary)
                          : C.cardBorder,
                      width: 1.5,
                    ),
                  ),
                );
              }),
            ),

            if (_error) ...[
              const SizedBox(height: 10),
              Text('Incorrect PIN, try again',
                  style: TextStyle(color: AppColors.red, fontSize: 12)),
            ],

            const SizedBox(height: 30),

            // Keypad
            SizedBox(
              width: 240,
              child: GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 14,
                  mainAxisSpacing: 14,
                  childAspectRatio: 1.3,
                ),
                itemCount: _keys.length,
                itemBuilder: (_, i) {
                  final k = _keys[i];
                  if (k.isEmpty) return const SizedBox.shrink();
                  final isDel = k == '⌫';
                  return GestureDetector(
                    onTap: () => _onKey(k),
                    child: Container(
                      decoration: BoxDecoration(
                        color: C.card,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: C.cardBorder),
                      ),
                      child: Center(
                        child: isDel
                            ? Icon(Icons.backspace_outlined,
                                color: C.textSub, size: 18)
                            : Text(k,
                                style: TextStyle(
                                    color: C.text,
                                    fontSize: 20,
                                    fontWeight: FontWeight.w600)),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
