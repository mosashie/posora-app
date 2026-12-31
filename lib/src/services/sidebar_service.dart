// lib/src/services/sidebar_service.dart
//
// Hide / show the left menu (sidebar) so a screen can use the full width.
//   • The small tab between the menu and the screen (or Ctrl+B / Cmd+B)
//     hides and shows it. The choice is remembered on THIS computer.
//   • Opening the POS screen hides the menu by itself (a bigger POS);
//     leaving POS shows it again - unless you hid/showed it yourself.

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SidebarService {
  SidebarService._();
  static final SidebarService instance = SidebarService._();

  static const _key = 'sidebar_collapsed';
  static const int _posIndex = 1;

  final RxBool collapsed = false.obs;
  bool _auto = false; // hidden by the POS rule (not by the user)
  bool _bound = false;

  Future<void> _load() async {
    try {
      final p = await SharedPreferences.getInstance();
      collapsed.value = p.getBool(_key) ?? false;
    } catch (e) {
      debugPrint('[sidebar] load failed: $e');
    }
  }

  /// Call once from the app shell with the selected menu number.
  void bind(RxInt nav) {
    if (_bound) return;
    _bound = true;
    _load().then((_) => _apply(nav.value));
    ever<int>(nav, _apply);
  }

  void _apply(int i) {
    if (i == _posIndex) {
      if (!collapsed.value) {
        _auto = true;
        collapsed.value = true;
      }
    } else if (_auto) {
      _auto = false;
      collapsed.value = false;
    }
  }

  Future<void> toggle() async {
    _auto = false;
    collapsed.value = !collapsed.value;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool(_key, collapsed.value);
    } catch (e) {
      debugPrint('[sidebar] save failed: $e');
    }
  }
}
