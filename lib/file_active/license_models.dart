// lib/file_active/license_models.dart

import 'license_key_algo.dart';

enum LicenseStage {
  /// Reading local SQLite — the very first frame.
  loading,

  /// Free trial or a paid plan is currently valid — go straight into the app.
  active,

  /// Trial / plan has run out — show the Key screen (3M / 6M / 1Y).
  expired,

  /// System clock is behind the last time the app ran — likely wound back
  /// to dodge expiry. Refuse to start.
  clockTampered,
}

class LicenseState {
  final LicenseStage stage;

  /// Random per-install Store ID shown on the key screen; keys are made for
  /// exactly this ID.
  final String installId;

  /// The plan of the most recently activated key. null while still on trial.
  final LicensePlan? plan;
  final DateTime? expiresAt;
  final DateTime? lastSeenAt;

  /// true until the first real key is ever activated.
  final bool isTrial;

  const LicenseState({
    required this.stage,
    this.installId = '',
    this.plan,
    this.expiresAt,
    this.lastSeenAt,
    this.isTrial = true,
  });

  int get daysLeft {
    if (expiresAt == null) return 0;
    final d = expiresAt!.difference(DateTime.now()).inHours / 24;
    return d.ceil().clamp(0, 100000);
  }
}

enum KeyOutcome { success, invalid, alreadyUsed, clockProblem }

class KeyResult {
  final KeyOutcome outcome;
  final LicensePlan? plan;
  final DateTime? newExpiry;
  const KeyResult(this.outcome, {this.plan, this.newExpiry});
}
