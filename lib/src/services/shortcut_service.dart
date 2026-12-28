// lib/src/services/shortcut_service.dart
//
// The POS keyboard shortcuts and which key each one uses. The user changes
// them in Settings → POS Settings → Keyboard shortcuts. Saved on THIS
// computer only.
//
//   Hold the cart · Discount · Recall a held cart · Search box

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum PosAction { hold, discount, recall, search }

class ShortcutService {
  ShortcutService._();
  static final ShortcutService instance = ShortcutService._();

  static final Map<PosAction, LogicalKeyboardKey> defaults = {
    PosAction.hold: LogicalKeyboardKey.keyH,
    PosAction.discount: LogicalKeyboardKey.keyD,
    PosAction.recall: LogicalKeyboardKey.keyR,
    PosAction.search: LogicalKeyboardKey.slash,
  };

  /// Current key of every action.
  final RxMap<PosAction, LogicalKeyboardKey> keys =
      <PosAction, LogicalKeyboardKey>{...defaults}.obs;

  static String title(PosAction a) {
    switch (a) {
      case PosAction.hold:
        return 'Hold the cart';
      case PosAction.discount:
        return 'Discount';
      case PosAction.recall:
        return 'Recall a held cart';
      case PosAction.search:
        return 'Go to the search box';
    }
  }

  static String subtitle(PosAction a) {
    switch (a) {
      case PosAction.hold:
        return 'Saves the cart so you can serve the next customer';
      case PosAction.discount:
        return 'Opens the discount box for this bill';
      case PosAction.recall:
        return 'Shows the held carts (press 1-9 to bring one back)';
      case PosAction.search:
        return 'Puts the cursor in the product search box';
    }
  }

  static String _prefKey(PosAction a) => 'pos_shortcut_${a.name}';

  /// Letters A-Z, F1-F12 and "/" can be used (they are never typed by a
  /// scanner as part of a number).
  static bool allowed(LogicalKeyboardKey k) {
    if (k == LogicalKeyboardKey.slash) return true;
    final id = k.keyId;
    if (id >= LogicalKeyboardKey.keyA.keyId &&
        id <= LogicalKeyboardKey.keyZ.keyId) {
      return true;
    }
    return _fKeys.contains(k);
  }

  static final List<LogicalKeyboardKey> _fKeys = [
    LogicalKeyboardKey.f1,
    LogicalKeyboardKey.f2,
    LogicalKeyboardKey.f3,
    LogicalKeyboardKey.f4,
    LogicalKeyboardKey.f5,
    LogicalKeyboardKey.f6,
    LogicalKeyboardKey.f7,
    LogicalKeyboardKey.f8,
    LogicalKeyboardKey.f9,
    LogicalKeyboardKey.f10,
    LogicalKeyboardKey.f11,
    LogicalKeyboardKey.f12,
  ];

  static String label(LogicalKeyboardKey k) {
    final l = k.keyLabel;
    return l.isEmpty ? k.debugName ?? '?' : l.toUpperCase();
  }

  String labelOf(PosAction a) => label(keys[a] ?? defaults[a]!);

  /// Which action does this key run? (null = none)
  PosAction? actionFor(LogicalKeyboardKey k) {
    for (final e in keys.entries) {
      if (e.value == k) return e.key;
    }
    return null;
  }

  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      for (final a in PosAction.values) {
        final id = p.getInt(_prefKey(a));
        if (id == null) continue;
        final k = LogicalKeyboardKey(id);
        if (allowed(k)) keys[a] = k;
      }
      // never keep two actions on one key
      final seen = <int>{};
      for (final a in PosAction.values) {
        if (!seen.add(keys[a]!.keyId)) keys[a] = defaults[a]!;
      }
    } catch (e) {
      debugPrint('[shortcuts] load failed: $e');
    }
  }

  /// Returns a message when the key cannot be used, otherwise null.
  Future<String?> set(PosAction a, LogicalKeyboardKey k) async {
    if (!allowed(k)) {
      return 'Use a letter (A-Z), an F key (F1-F12) or "/".';
    }
    final other = actionFor(k);
    if (other != null && other != a) {
      return '${label(k)} is already used for "${title(other)}". '
          'Change that one first.';
    }
    keys[a] = k;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setInt(_prefKey(a), k.keyId);
    } catch (e) {
      debugPrint('[shortcuts] save failed: $e');
    }
    return null;
  }

  Future<void> resetAll() async {
    keys.assignAll(defaults);
    try {
      final p = await SharedPreferences.getInstance();
      for (final a in PosAction.values) {
        await p.remove(_prefKey(a));
      }
    } catch (_) {}
  }
}
