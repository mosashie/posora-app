// lib/src/views/license/clock_error_screen.dart
//
// Shown when LicenseService detects the system clock is behind the last
// time the app confirmed it ran — i.e. someone (or something) wound the
// Windows clock backwards, most likely to dodge trial/license expiry.
// Fully blocking: there's no way through this screen except fixing the
// system clock and hitting Recheck.

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:posora/src/theme/ai_app_theme.dart';

import 'license_models.dart';
import 'license_router.dart';
import 'license_service.dart';

class ClockErrorScreen extends StatefulWidget {
  /// Where to go once the clock is fixed and the state resolves to
  /// something other than clockTampered. Carried forward from wherever the
  /// license check began — usually AppShell.
  final Widget nextScreen;
  const ClockErrorScreen({super.key, required this.nextScreen});

  @override
  State<ClockErrorScreen> createState() => _ClockErrorScreenState();
}

class _ClockErrorScreenState extends State<ClockErrorScreen> {
  bool _checking = false;

  Future<void> _recheck() async {
    setState(() => _checking = true);
    final state = await LicenseService.instance.load();
    if (!mounted) return;
    setState(() => _checking = false);
    if (state.stage != LicenseStage.clockTampered) {
      navigateToResolved(context, state, widget.nextScreen);
    } else {
      // Still tampered — just refresh the displayed "detected" time so
      // the shop owner can see their fix attempt didn't take effect yet.
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = LicenseService.instance.cached;
    final fmt = DateFormat('d MMM yyyy, h:mm a');

    return Scaffold(
      backgroundColor: C.bg,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
            child: Column(children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                    color: AppColors.red.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(14)),
                child: const Icon(Icons.access_time_filled_rounded,
                    color: AppColors.red, size: 28),
              ),
              const SizedBox(height: 16),
              Text('Incorrect System Date/Time',
                  style: TextStyle(
                      color: C.text,
                      fontSize: 19,
                      fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Text(
                  'Your Windows clock appears to have been moved backwards. '
                  'Please correct your system date and time in Windows '
                  'Settings, then try again.',
                  textAlign: TextAlign.center,
                  style:
                      TextStyle(color: C.textSub, fontSize: 13)),
              const SizedBox(height: 24),
              if (s?.lastSeenAt != null)
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                      color: C.card,
                      borderRadius: BorderRadius.circular(10),
                      border:
                          Border.all(color: AppColors.red.withOpacity(0.3))),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _row('Your device says', fmt.format(DateTime.now())),
                        const SizedBox(height: 6),
                        _row('Expected at least',
                            fmt.format(s!.lastSeenAt!.toLocal())),
                      ]),
                ),
              const SizedBox(height: 20),
              GestureDetector(
                onTap: _checking ? null : _recheck,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  decoration: BoxDecoration(
                      color:
                          _checking ? C.cardBorder : AppColors.primary,
                      borderRadius: BorderRadius.circular(10)),
                  child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.refresh_rounded,
                            size: 16, color: Colors.white),
                        const SizedBox(width: 8),
                        Text(
                            _checking ? 'Checking…' : "I've Fixed It — Recheck",
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w700)),
                      ]),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _row(String label, String value) => Row(children: [
        Expanded(
            child: Text(label,
                style:
                    TextStyle(color: C.textMuted, fontSize: 12))),
        Text(value,
            style: TextStyle(
                color: C.text,
                fontSize: 12,
                fontWeight: FontWeight.w600)),
      ]);
}
