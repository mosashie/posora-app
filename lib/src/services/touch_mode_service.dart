// lib/src/services/touch_mode_service.dart
//
// Touch mode (Settings → POS Settings).
//   ON  → the POS shows an on-screen keyboard whenever a text box is active,
//         so the shop can work with a touch screen and no keyboard.
//   OFF → no on-screen keyboard: everything is done from the physical
//         keyboard (scan → price → Cash → amount → Enter → Enter).
//
// Saved on THIS computer only (a shop can have a touch PC at the counter and
// a normal PC in the office).

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

class TouchModeService {
  TouchModeService._();
  static final TouchModeService instance = TouchModeService._();

  static const _key = 'pos_touch_mode';

  final RxBool enabled = false.obs;


  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      enabled.value = p.getBool(_key) ?? false;
    } catch (e) {
      debugPrint('[touchmode] load failed: $e');
    }
  }

  Future<void> set(bool on) async {
    enabled.value = on;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool(_key, on);
    } catch (e) {
      debugPrint('[touchmode] save failed: $e');
    }
  }
}
