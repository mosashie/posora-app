// lib/src/services/remember_user_service.dart
//
// "Remember me on this PC": keeps ONLY the username, so the login form is
// filled and the person just types the password. The password is never
// saved anywhere. Logging out clears it.

import 'package:shared_preferences/shared_preferences.dart';

class RememberUserService {
  RememberUserService._();

  static const _key = 'remember_username';

  /// The saved username, '' when there is none.
  static Future<String> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      return p.getString(_key) ?? '';
    } catch (_) {
      return '';
    }
  }

  static Future<void> save(String username) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_key, username);
    } catch (_) {/* not critical */}
  }

  static Future<void> clear() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.remove(_key);
    } catch (_) {/* not critical */}
  }
}
