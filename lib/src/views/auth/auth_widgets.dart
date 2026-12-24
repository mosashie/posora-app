// lib/src/views/auth/auth_widgets.dart
// Shared pieces for the login / owner-creation / recovery screens.

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:posora/src/controllers/settings_controller.dart';
import 'package:posora/src/theme/ai_app_theme.dart';

/// Centered card on the app background with the shop name on top.
class AuthFrame extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget child;
  const AuthFrame(
      {super.key,
      required this.title,
      required this.subtitle,
      required this.child});

  @override
  Widget build(BuildContext context) {
    final s = Get.find<SettingsController>();
    return Scaffold(
      backgroundColor: C.bg,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: C.card,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: C.cardBorder),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Center(child: Image.asset('assets/logo.png')),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Obx(() => Text(
                          s.businessName.value.trim().isEmpty
                              ? 'Posora POS'
                              : s.businessName.value,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: C.text,
                              fontSize: 17,
                              fontWeight: FontWeight.w800))),
                    ),
                  ]),
                  const SizedBox(height: 22),
                  Text(title,
                      style: TextStyle(
                          color: C.text,
                          fontSize: 20,
                          fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text(subtitle,
                      style: TextStyle(color: C.textSub, fontSize: 13)),
                  const SizedBox(height: 20),
                  child,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

InputDecoration authDeco(String label,
        {IconData? icon, Widget? suffix, String? hint}) =>
    InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: TextStyle(color: C.textSub, fontSize: 13),
      hintStyle: TextStyle(color: C.textMuted, fontSize: 13),
      prefixIcon: icon == null ? null : Icon(icon, size: 18, color: C.textSub),
      suffixIcon: suffix,
      filled: true,
      fillColor: C.bg,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: C.cardBorder)),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: C.cardBorder)),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.5)),
    );

Widget authError(String? msg) => msg == null
    ? const SizedBox.shrink()
    : Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppColors.red.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.red.withOpacity(0.35)),
        ),
        child: Text(msg,
            style: const TextStyle(color: AppColors.red, fontSize: 12.5)),
      );

Widget authPrimaryButton(String label, VoidCallback? onTap,
        {bool busy = false}) =>
    SizedBox(
      width: double.infinity,
      child: GestureDetector(
        onTap: busy ? null : onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
              color: (busy || onTap == null)
                  ? C.cardBorder
                  : AppColors.primary,
              borderRadius: BorderRadius.circular(10)),
          child: Center(
            child: Text(busy ? 'Please wait…' : label,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w800)),
          ),
        ),
      ),
    );
