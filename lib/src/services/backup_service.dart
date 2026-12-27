// lib/src/services/backup_service.dart
//
// Full backup of the shop's database — ONE file that holds everything:
// products, sales, customers, kata, expenses, suppliers, stock receipts,
// users and passwords, the logo, the price code and all settings.
//
//  • Back up now      → "Posora-manual-YYYYMMDD-HHMM.db"
//  • Automatic        → when Posora starts, and about every hour while
//                       something has changed ("Posora-auto-…db")
//  • Extra copy       → every backup is also copied to a second folder
//                       (a USB stick, or a OneDrive / Google Drive folder)
//  • Restore          → validates the file, saves a safety copy of the
//                       current data first, keeps this PC's licence, then
//                       Posora closes and is opened again.
//
// Backups are made on the main PC only (an extra PC on the LAN has no
// database of its own).

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:get/get.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:posora/db/database_helper.dart';
import 'package:posora/lan/lan_config.dart';

class BackupInfo {
  final File file;
  final DateTime time;
  final int bytes;
  final String kind; // manual | auto | safety
  const BackupInfo(this.file, this.time, this.bytes, this.kind);
  String get name => p.basename(file.path);
}

class BackupService {
  BackupService._();
  static final BackupService instance = BackupService._();

  /// Newest first.
  final backups = <BackupInfo>[].obs;
  final busy = false.obs;
  final autoEnabled = true.obs;

  /// A second folder that receives a copy of every backup ('' = none).
  final extraFolder = ''.obs;

  /// Last problem with the extra folder (USB removed, ...), '' = fine.
  final extraError = ''.obs;

  DateTime? get lastBackup => backups.isEmpty ? null : backups.first.time;

  static const _keepAuto = 60;
  static const _minGapAuto = Duration(minutes: 60);

  bool _started = false;
  bool _dirty = false;
  Timer? _timer;

  // ── Folders / config ─────────────────────────────────────────────────────

  Future<Directory> mainDir() async {
    final docs = await getApplicationDocumentsDirectory();
    final d = Directory(p.join(docs.path, 'Posora Backups'));
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  Future<File> _cfgFile() async {
    final dir = await getApplicationSupportDirectory();
    await dir.create(recursive: true);
    return File(p.join(dir.path, 'backup_config.json'));
  }

  Future<void> _loadConfig() async {
    try {
      final f = await _cfgFile();
      if (!await f.exists()) return;
      final j = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      autoEnabled.value = j['auto'] != false;
      extraFolder.value = (j['extraFolder'] as String?) ?? '';
    } catch (e) {
      debugPrint('[backup] config load failed: $e');
    }
  }

  Future<void> _saveConfig() async {
    try {
      final f = await _cfgFile();
      await f.writeAsString(jsonEncode(
          {'auto': autoEnabled.value, 'extraFolder': extraFolder.value}));
    } catch (e) {
      debugPrint('[backup] config save failed: $e');
    }
  }

  Future<void> setAuto(bool on) async {
    autoEnabled.value = on;
    await _saveConfig();
  }

  Future<void> setExtraFolder(String path) async {
    extraFolder.value = path;
    extraError.value = '';
    await _saveConfig();
  }

  bool get canBackupHere => !LanConfig.instance.isClient;

  // ── Start (called once when the app is running) ──────────────────────────

  Future<void> startAuto() async {
    if (_started) return;
    _started = true;
    await _loadConfig();
    await refresh();
    if (!canBackupHere) return;

    DatabaseHelper.instance.onChange.listen((t) {
      if (t != 'app_kv') _dirty = true;
    });

    // one backup shortly after start (not while the app is still opening)
    Future.delayed(const Duration(seconds: 25), () async {
      final last = lastBackup;
      if (autoEnabled.value &&
          (last == null ||
              DateTime.now().difference(last) > const Duration(hours: 6))) {
        await backupNow(auto: true);
      }
    });

    _timer = Timer.periodic(const Duration(minutes: 20), (_) async {
      if (!autoEnabled.value || !_dirty || busy.value) return;
      final last = lastBackup;
      if (last != null && DateTime.now().difference(last) < _minGapAuto) {
        return;
      }
      await backupNow(auto: true);
    });
  }

  // ── List ─────────────────────────────────────────────────────────────────

  Future<void> refresh() async {
    try {
      final dir = await mainDir();
      final out = <BackupInfo>[];
      await for (final e in dir.list()) {
        if (e is! File) continue;
        final n = p.basename(e.path);
        if (!n.startsWith('Posora-') || !n.endsWith('.db')) continue;
        final st = await e.stat();
        final kind = n.startsWith('Posora-auto-')
            ? 'auto'
            : n.startsWith('Posora-safety-')
                ? 'safety'
                : 'manual';
        out.add(BackupInfo(e, st.modified, st.size, kind));
      }
      out.sort((a, b) => b.time.compareTo(a.time));
      backups.assignAll(out);
    } catch (e) {
      debugPrint('[backup] refresh failed: $e');
    }
  }

  // ── Back up ──────────────────────────────────────────────────────────────

  static String _stamp(DateTime n) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${n.year}${two(n.month)}${two(n.day)}-${two(n.hour)}${two(n.minute)}${two(n.second)}';
  }

  /// A consistent copy of the open database. VACUUM INTO is safe while the
  /// shop keeps selling; if this SQLite is too old for it, the log is flushed
  /// and the file is copied instead.
  Future<void> _snapshot(String dest) async {
    final db = await DatabaseHelper.instance.database;
    final f = File(dest);
    if (await f.exists()) await f.delete();
    try {
      await db.execute("VACUUM INTO '${dest.replaceAll("'", "''")}'");
    } catch (e) {
      debugPrint('[backup] VACUUM INTO failed ($e) → file copy');
      try {
        await db.execute('PRAGMA wal_checkpoint(TRUNCATE)');
      } catch (_) {}
      final src = await DatabaseHelper.instance.getDatabasePath();
      await File(src).copy(dest);
    }
  }

  /// Returns the path of the new backup, or null when it failed.
  Future<String?> backupNow({bool auto = false, String kind = ''}) async {
    if (!canBackupHere || busy.value) return null;
    busy.value = true;
    try {
      final dir = await mainDir();
      final tag = kind.isNotEmpty ? kind : (auto ? 'auto' : 'manual');
      final name = 'Posora-$tag-${_stamp(DateTime.now())}.db';
      final path = p.join(dir.path, name);
      await _snapshot(path);
      _dirty = false;

      // second copy (USB / cloud folder)
      final extra = extraFolder.value;
      if (extra.isNotEmpty) {
        try {
          final d = Directory(extra);
          if (!await d.exists()) {
            throw 'Folder not found — is the USB stick plugged in?';
          }
          await File(path).copy(p.join(extra, name));
          extraError.value = '';
        } catch (e) {
          extraError.value = 'Extra copy failed: $e';
        }
      }

      await _prune();
      await refresh();
      return path;
    } catch (e) {
      debugPrint('[backup] failed: $e');
      return null;
    } finally {
      busy.value = false;
    }
  }

  Future<void> _prune() async {
    try {
      await refresh();
      final autos = backups.where((b) => b.kind == 'auto').toList();
      for (var i = _keepAuto; i < autos.length; i++) {
        try {
          await autos[i].file.delete();
        } catch (_) {}
      }
    } catch (_) {}
  }

  // ── Restore ──────────────────────────────────────────────────────────────

  /// Checks that [file] is a Posora database. Returns null when fine,
  /// otherwise a message.
  Future<String?> validate(File file) async {
    if (!await file.exists()) return 'File not found.';
    Database? db;
    try {
      db = await databaseFactory.openDatabase(file.path,
          options: OpenDatabaseOptions(readOnly: true, singleInstance: false));
      final ok = await db.rawQuery('PRAGMA integrity_check');
      if (ok.isEmpty || ok.first.values.first != 'ok') {
        return 'This backup file is damaged.';
      }
      final t = await db.rawQuery("SELECT name FROM sqlite_master WHERE type='table'");
      final names = t.map((r) => r['name']).toSet();
      for (final need in ['products', 'sales', 'customers', 'settings']) {
        if (!names.contains(need)) {
          return 'This is not a Posora backup (table "$need" is missing).';
        }
      }
      return null;
    } catch (e) {
      return 'This file cannot be opened as a Posora backup.';
    } finally {
      await db?.close();
    }
  }

  /// Replaces ALL current data with the backup. On success the caller must
  /// close the app (the data on screen is old). Returns null on success,
  /// otherwise a message (nothing was changed in that case).
  Future<String?> restore(File backup) async {
    if (!canBackupHere) {
      return 'Restore must be done on the main PC.';
    }
    if (busy.value) return 'Another backup is running. Try again in a moment.';
    busy.value = true;
    try {
      final bad = await validate(backup);
      if (bad != null) return bad;

      final dbPath = await DatabaseHelper.instance.getDatabasePath();
      final tmp = '$dbPath.restore';
      if (await File(tmp).exists()) await File(tmp).delete();

      // 1) safety copy of what is there now
      final dir = await mainDir();
      final safety = p.join(dir.path, 'Posora-safety-${_stamp(DateTime.now())}.db');
      await _snapshot(safety);

      // 2) work on a copy; keep this PC's licence (restoring an old file must
      //    not reset the trial or the activation)
      await backup.copy(tmp);
      Database? t;
      try {
        t = await databaseFactory.openDatabase(tmp,
            options: OpenDatabaseOptions(singleInstance: false));
        try {
          await t.execute("ATTACH DATABASE '${dbPath.replaceAll("'", "''")}' AS cur");
          await t.execute('DELETE FROM license_state');
          await t.execute('INSERT INTO license_state SELECT * FROM cur.license_state');
          await t.execute('DETACH DATABASE cur');
        } catch (e) {
          debugPrint('[backup] licence carry-over skipped: $e');
        }
        // fold everything into the single file
        try {
          await t.execute('PRAGMA wal_checkpoint(TRUNCATE)');
        } catch (_) {}
      } finally {
        await t?.close();
      }

      // 3) swap the files
      await DatabaseHelper.instance.close();
      for (final ext in ['-wal', '-shm']) {
        final f = File('$dbPath$ext');
        if (await f.exists()) await f.delete();
      }
      await File(dbPath).delete();
      await File(tmp).rename(dbPath);
      return null;
    } catch (e) {
      debugPrint('[backup] restore failed: $e');
      return 'Restore failed: $e';
    } finally {
      busy.value = false;
    }
  }

  // ── Helpers ──────────────────────────────────────────────────────────────

  Future<void> openFolder() async {
    final dir = await mainDir();
    try {
      if (Platform.isMacOS) {
        await Process.run('open', [dir.path]);
      } else if (Platform.isWindows) {
        await Process.run('explorer', [dir.path]);
      } else {
        await Process.run('xdg-open', [dir.path]);
      }
    } catch (e) {
      debugPrint('[backup] open folder failed: $e');
    }
  }
}
