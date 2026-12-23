import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:posora/src/controllers/settings_controller.dart';

// ═══════════════════════════════════════════════════════════════════════════════
//  C — Dynamic color helper
//  Usage in widgets: C.bg, C.card, C.text etc.
//  Returns dark or light value based on current theme setting.
// ═══════════════════════════════════════════════════════════════════════════════

class C {
  C._();

  static bool get _isDark {
    try {
      return Get.find<SettingsController>().themeMode.value ==
          AppThemeMode.dark;
    } catch (_) {
      return true; // default dark
    }
  }

  // ── Surfaces ──────────────────────────────────────────────────────────────
  static Color get bg =>
      _isDark ? const Color(0xFF0F1117) : const Color(0xFFF4F6FA);
  static Color get sidebar =>
      _isDark ? const Color(0xFF161B27) : const Color(0xFFFFFFFF);
  static Color get card =>
      _isDark ? const Color(0xFF1C2333) : const Color(0xFFFFFFFF);
  static Color get cardBorder =>
      _isDark ? const Color(0xFF2A3347) : const Color(0xFFE2E6F0);

  // ── Text ──────────────────────────────────────────────────────────────────
  static Color get text =>
      _isDark ? const Color(0xFFE8EAF0) : const Color(0xFF1A1D2E);
  static Color get textSub =>
      _isDark ? const Color(0xFF8B95A8) : const Color(0xFF5A6070);
  static Color get textMuted =>
      _isDark ? const Color(0xFF4A5568) : const Color(0xFF9AA0B0);
}

// ═══════════════════════════════════════════════════════════════════════════════
//  AppColors — kept for backward compatibility (const dark values)
//  New code should use C.bg, C.card etc. for theme-aware colors
// ═══════════════════════════════════════════════════════════════════════════════

class AppColors {
  AppColors._();

  // Surfaces (dark — existing widgets keep working)
  static const background = Color(0xFF0F1117);
  static const sidebar = Color(0xFF161B27);
  static const card = Color(0xFF1C2333);
  static const cardBorder = Color(0xFF2A3347);

  // Brand
  static const primary = Color(0xFF4F6EF7);
  static const primaryLight = Color(0xFF6B87FF);
  static const accent = Color(0xFF00C896);

  // Text
  static const textPrimary = Color(0xFFE8EAF0);
  static const textSecondary = Color(0xFF8B95A8);
  static const textMuted = Color(0xFF4A5568);

  // Semantic
  static const green = Color(0xFF00C896);
  static const red = Color(0xFFFF4D6A);
  static const orange = Color(0xFFFF8C42);
  static const purple = Color(0xFF9B59B6);
  static const blue = Color(0xFF4F6EF7);

  static const insightBg = Color(0xFF1A1040);
  static const insightBorder = Color(0xFF6B46C1);

  static const statusOverdue = Color(0xFFFF4D6A);
  static const statusPending = Color(0xFFFFB020);
  static const statusRecent = Color(0xFF00C896);

  static const chartRevenue = Color(0xFF4F6EF7);
  static const chartProfit = Color(0xFF00C896);
  static const chartExpense = Color(0xFFFF4D6A);

  static const catGroceries = Color(0xFF4F6EF7);
  static const catBeverages = Color(0xFF00C896);
  static const catSnacks = Color(0xFFFF8C42);
  static const catOther = Color(0xFF6B7280);
}

// ═══════════════════════════════════════════════════════════════════════════════
//  AppTheme
// ═══════════════════════════════════════════════════════════════════════════════

class AppTheme {
  AppTheme._();

  static ThemeData get dark => ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF0F1117),
        fontFamily: 'Inter',
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF4F6EF7),
          secondary: Color(0xFF00C896),
          surface: Color(0xFF1C2333),
          error: Color(0xFFFF4D6A),
        ),
        cardTheme: const CardThemeData(
          color: Color(0xFF1C2333),
          elevation: 0,
        ),
        dividerColor: const Color(0xFF2A3347),
        dialogBackgroundColor: const Color(0xFF1C2333),
        textTheme: const TextTheme(
          bodyMedium: TextStyle(color: Color(0xFFE8EAF0)),
          bodySmall: TextStyle(color: Color(0xFF8B95A8)),
        ),
        switchTheme: SwitchThemeData(
          thumbColor: WidgetStateProperty.resolveWith((s) =>
              s.contains(WidgetState.selected)
                  ? const Color(0xFF00C896)
                  : const Color(0xFF4A5568)),
          trackColor: WidgetStateProperty.resolveWith((s) =>
              s.contains(WidgetState.selected)
                  ? const Color(0xFF00C896).withOpacity(0.4)
                  : const Color(0xFF2A3347)),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFF0F1117),
          hintStyle: const TextStyle(color: Color(0xFF4A5568)),
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xFF2A3347))),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xFF2A3347))),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide:
                  const BorderSide(color: Color(0xFF4F6EF7), width: 1.5)),
        ),
      );

  static ThemeData get light => ThemeData(
        brightness: Brightness.light,
        scaffoldBackgroundColor: const Color(0xFFF4F6FA),
        fontFamily: 'Inter',
        colorScheme: const ColorScheme.light(
          primary: Color(0xFF4F6EF7),
          secondary: Color(0xFF00C896),
          surface: Color(0xFFFFFFFF),
          error: Color(0xFFFF4D6A),
        ),
        cardTheme: const CardThemeData(
          color: Color(0xFFFFFFFF),
          elevation: 0,
        ),
        dividerColor: const Color(0xFFE2E6F0),
        dialogBackgroundColor: const Color(0xFFFFFFFF),
        textTheme: const TextTheme(
          bodyMedium: TextStyle(color: Color(0xFF1A1D2E)),
          bodySmall: TextStyle(color: Color(0xFF5A6070)),
        ),
        switchTheme: SwitchThemeData(
          thumbColor: WidgetStateProperty.resolveWith((s) =>
              s.contains(WidgetState.selected)
                  ? const Color(0xFF00C896)
                  : Colors.white),
          trackColor: WidgetStateProperty.resolveWith((s) =>
              s.contains(WidgetState.selected)
                  ? const Color(0xFF00C896).withOpacity(0.4)
                  : const Color(0xFFE2E6F0)),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFFF4F6FA),
          hintStyle: const TextStyle(color: Color(0xFF9AA0B0)),
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xFFE2E6F0))),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xFFE2E6F0))),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide:
                  const BorderSide(color: Color(0xFF4F6EF7), width: 1.5)),
        ),
      );
}
