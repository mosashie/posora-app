// lib/file_active/license_service.dart
//
// Fully offline licensing. No Firebase, no device ID.
//
//   Fresh install → a free trial starts automatically (no questions asked).
//   Trial ends    → Key screen: 3 months / 6 months / 1 year, each with its
//                   own key that you generate from the terminal.
//   Key entered   → time is ADDED on top of whatever is left.
//
// The tables are created here on first use (CREATE TABLE IF NOT EXISTS),
// so you do NOT need to touch database_helper.dart.
//
// Existing installs: if the old `license_state` row exists and was already
// registered, its expiry is carried over so current shops don't get a fresh
// trial. Otherwise a new trial starts.
//
// Clock-rollback check: `last_seen_time` is a forward-only high-water mark
// stored in UTC. If "now" is ever behind it (beyond 10 min tolerance), the
// app refuses to start.

import 'package:sqflite/sqflite.dart';

import 'package:posora/db/database_helper.dart';
import 'license_key_algo.dart';
import 'license_models.dart';

class LicenseService {
  LicenseService._();
  static final LicenseService instance = LicenseService._();

  /// Length of the free trial that starts automatically after install —
  /// every new user gets the same 2 months (60 days), no sign-up needed.
  static const int trialDays = 60;

  static const _rollbackTolerance = Duration(minutes: 10);

  /// ⚠️ TESTING ONLY — keep null for real builds. Set e.g. `Duration(minutes: 2)`
  /// to make a NEW trial / key expire in minutes. (Delete the app's DB or use
  /// the debug reset link to start a new trial after changing it.)
  static const Duration? debugDurationOverride = null;

  static const _table = 'license_v2';
  static const _usedTable = 'license_used_keys';

  LicenseState? _cached;
  LicenseState? get cached => _cached;

  Future<void> _ensureTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $_table (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        installed_at TEXT NOT NULL,
        install_id TEXT,
        plan TEXT,
        activated_at TEXT,
        expires_at TEXT,
        last_seen_time TEXT,
        is_trial INTEGER NOT NULL DEFAULT 1
      )
    ''');
    // Table created by an earlier build → add the new column.
    try {
      await db.execute('ALTER TABLE $_table ADD COLUMN install_id TEXT');
    } catch (_) {/* already there */}
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $_usedTable (
        sig TEXT PRIMARY KEY,
        plan TEXT NOT NULL,
        used_at TEXT NOT NULL
      )
    ''');
  }

  DateTime? _parse(String? iso) => iso == null ? null : DateTime.tryParse(iso);

  /// First run: carry over a registered legacy license, else start a trial.
  Future<void> _createInitialRow(Database db, DateTime now) async {
    Map<String, Object?>? legacy;
    try {
      final t = await db.rawQuery(
          "SELECT name FROM sqlite_master WHERE type='table' AND name='license_state'");
      if (t.isNotEmpty) {
        final l = await db.query('license_state', where: 'id = 1');
        if (l.isNotEmpty &&
            (l.first['registered'] as int? ?? 0) == 1 &&
            l.first['expires_at'] != null) {
          legacy = l.first;
        }
      }
    } catch (_) {/* no legacy table — ignore */}

    final nowIso = now.toIso8601String();
    if (legacy != null) {
      await db.insert(
        _table,
        {
          'id': 1,
          'installed_at': legacy['activated_at'] ?? nowIso,
          'install_id': LicenseKeyAlgo.newStoreId(),
          'plan': null,
          'activated_at': legacy['activated_at'],
          'expires_at': legacy['expires_at'],
          'last_seen_time': legacy['last_seen_time'] ?? nowIso,
          'is_trial': legacy['is_trial'] ?? 1,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      return;
    }

    final expires =
        now.add(debugDurationOverride ?? const Duration(days: trialDays));
    await db.insert(
      _table,
      {
        'id': 1,
        'installed_at': nowIso,
        'install_id': LicenseKeyAlgo.newStoreId(),
        'plan': null,
        'activated_at': nowIso,
        'expires_at': expires.toIso8601String(),
        'last_seen_time': nowIso,
        'is_trial': 1,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Call once at startup.
  ///   clockTampered → Clock Error screen
  ///   expired       → Key screen
  ///   active        → straight into the app
  Future<LicenseState> load() async {
    final db = await DatabaseHelper.instance.database;
    await _ensureTables(db);

    final now = DateTime.now().toUtc();
    var rows = await db.query(_table, where: 'id = 1');
    if (rows.isEmpty) {
      await _createInitialRow(db, now);
      rows = await db.query(_table, where: 'id = 1');
    }

    final r = rows.first;

    // Every install gets its own random Store ID (older rows get one now).
    var installId = (r['install_id'] as String?) ?? '';
    if (installId.isEmpty) {
      installId = LicenseKeyAlgo.newStoreId();
      await db.update(_table, {'install_id': installId}, where: 'id = 1');
    }

    final expiresAt = _parse(r['expires_at'] as String?);
    final lastSeen = _parse(r['last_seen_time'] as String?);
    final isTrial = (r['is_trial'] as int? ?? 1) == 1;
    final plan = LicensePlan.fromCode(r['plan'] as String?);

    // ── Clock rollback check ──────────────────────────────────────────
    if (lastSeen != null &&
        now.isBefore(lastSeen.subtract(_rollbackTolerance))) {
      // Do NOT move last_seen_time backwards.
      return _cached = LicenseState(
        stage: LicenseStage.clockTampered,
        installId: installId,
        plan: plan,
        expiresAt: expiresAt,
        lastSeenAt: lastSeen,
        isTrial: isTrial,
      );
    }

    await db.update(_table, {'last_seen_time': now.toIso8601String()},
        where: 'id = 1');

    final stage = (expiresAt != null && expiresAt.isAfter(now))
        ? LicenseStage.active
        : LicenseStage.expired;

    return _cached = LicenseState(
      stage: stage,
      installId: installId,
      plan: plan,
      expiresAt: expiresAt,
      lastSeenAt: now,
      isTrial: isTrial,
    );
  }

  /// Optional: call from a periodic Timer to narrow the mid-session
  /// clock-rollback window.
  Future<void> touch() async {
    if (_cached == null || _cached!.stage == LicenseStage.clockTampered) return;
    final db = await DatabaseHelper.instance.database;
    await db.update(
        _table, {'last_seen_time': DateTime.now().toUtc().toIso8601String()},
        where: 'id = 1');
  }

  /// Key screen — fully offline. A valid key adds its plan's days on top of
  /// whatever time is left (so renewing early never wastes days).
  /// Each key can be accepted only once per install.
  Future<KeyResult> activateWithKey(String key) async {
    final state = _cached ?? await load();
    if (state.stage == LicenseStage.clockTampered) {
      return const KeyResult(KeyOutcome.clockProblem);
    }

    final parsed = LicenseKeyAlgo.parse(key, storeId: state.installId);
    if (parsed == null) return const KeyResult(KeyOutcome.invalid);

    final db = await DatabaseHelper.instance.database;
    await _ensureTables(db);

    final used =
        await db.query(_usedTable, where: 'sig = ?', whereArgs: [parsed.sig]);
    if (used.isNotEmpty) {
      return KeyResult(KeyOutcome.alreadyUsed, plan: parsed.plan);
    }

    final now = DateTime.now().toUtc();
    final current = state.expiresAt;
    final base = (current != null && current.isAfter(now)) ? current : now;
    final newExpiry =
        base.add(debugDurationOverride ?? Duration(days: parsed.plan.days));

    await db.transaction((txn) async {
      await txn.insert(_usedTable, {
        'sig': parsed.sig,
        'plan': parsed.plan.code,
        'used_at': now.toIso8601String(),
      });
      await txn.update(
        _table,
        {
          'plan': parsed.plan.code,
          'activated_at': now.toIso8601String(),
          'expires_at': newExpiry.toIso8601String(),
          'last_seen_time': now.toIso8601String(),
          'is_trial': 0,
        },
        where: 'id = 1',
      );
    });

    await load();
    return KeyResult(KeyOutcome.success,
        plan: parsed.plan, newExpiry: newExpiry);
  }

  /// ⚠️ TESTING ONLY — wipes the license so the next load() starts a fresh
  /// trial. Only reachable from UI wrapped in `if (kDebugMode)`.
  Future<void> debugReset() async {
    final db = await DatabaseHelper.instance.database;
    await _ensureTables(db);
    await db.delete(_table, where: 'id = 1');
    await db.delete(_usedTable);
    _cached = null;
  }
}
