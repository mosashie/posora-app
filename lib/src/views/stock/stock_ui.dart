// lib/src/views/stock/stock_ui.dart
// Small shared widgets for the stock-receiving screens (same look as the
// rest of Posora: C.* theme colours, AppColors.primary buttons).

import 'package:flutter/material.dart';
import 'package:posora/src/theme/ai_app_theme.dart';

Widget sLabel(String t) => Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Text(t,
          style: TextStyle(
              color: C.textSub, fontSize: 11, fontWeight: FontWeight.w600)),
    );

InputDecoration sDeco({String hint = '', bool dense = false}) =>
    InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: C.textMuted, fontSize: 13),
      isDense: true,
      filled: true,
      fillColor: C.bg,
      contentPadding: EdgeInsets.symmetric(
          horizontal: dense ? 8 : 12, vertical: dense ? 8 : 10),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: C.cardBorder)),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: C.cardBorder)),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.5)),
    );

Widget sChip(String label, bool selected, VoidCallback onTap) =>
    GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary.withOpacity(0.15) : C.bg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
              color: selected ? AppColors.primary : C.cardBorder,
              width: selected ? 1.5 : 1),
        ),
        child: Text(label,
            style: TextStyle(
                color: selected ? AppColors.primary : C.textSub,
                fontSize: 12,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400)),
      ),
    );

/// Filled (primary) or outlined button.
Widget sButton(String label, VoidCallback? onTap,
    {IconData? icon, bool primary = false, Color? color, bool busy = false}) {
  final enabled = onTap != null && !busy;
  final bg = primary
      ? (enabled ? (color ?? AppColors.primary) : C.cardBorder)
      : C.card;
  final fg = primary ? Colors.white : (color ?? C.text);
  return GestureDetector(
    onTap: enabled ? onTap : null,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        border: primary ? null : Border.all(color: C.cardBorder),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[
          Icon(icon, size: 15, color: fg),
          const SizedBox(width: 7),
        ],
        Text(busy ? 'Please wait…' : label,
            style: TextStyle(
                color: fg, fontSize: 13, fontWeight: FontWeight.w600)),
      ]),
    ),
  );
}

Widget sCard({required Widget child, EdgeInsets? padding}) => Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: C.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: C.cardBorder),
      ),
      child: child,
    );

String fmtMoney(double v) {
  final s = v.round().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return 'Rs $b';
}
