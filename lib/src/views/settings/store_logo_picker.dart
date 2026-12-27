// lib/src/views/settings/store_logo_picker.dart
// Settings → Business Profile: choose / remove the logo printed on receipts.

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:posora/src/services/store_logo_service.dart';
import 'package:posora/src/theme/ai_app_theme.dart';

class StoreLogoPicker extends StatelessWidget {
  const StoreLogoPicker({super.key});

  Future<void> _choose() async {
    final err = await StoreLogoService.instance.pickAndSave();
    if (err == null) {
      Get.snackbar('✅ Logo saved', 'It will print at the top of receipts',
          backgroundColor: const Color(0xFF0D2E1F),
          colorText: AppColors.green,
          duration: const Duration(seconds: 2));
    } else if (err != 'cancelled') {
      Get.snackbar('Not saved', err,
          backgroundColor: const Color(0xFF2A1A1A),
          colorText: AppColors.red,
          duration: const Duration(seconds: 4));
    }
  }

  @override
  Widget build(BuildContext context) {
    final svc = StoreLogoService.instance;
    return Obx(() {
      final bytes = svc.logo.value;
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: C.cardBorder),
        ),
        child: Row(children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: C.cardBorder),
            ),
            child: bytes == null
                ? Icon(Icons.image_outlined, color: C.textMuted, size: 30)
                : Padding(
                    padding: const EdgeInsets.all(4),
                    child: Image.memory(bytes, fit: BoxFit.contain),
                  ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Receipt logo (optional)',
                  style: TextStyle(
                      color: C.text, fontSize: 13, fontWeight: FontWeight.w700)),
              const SizedBox(height: 3),
              Text(
                  bytes == null
                      ? 'Add your logo. It prints at the top of every receipt, above the store name. A simple black logo on a white background prints best.'
                      : 'This logo prints at the top of every receipt and statement.',
                  style: TextStyle(color: C.textSub, fontSize: 11.5)),
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 8, children: [
                _btn(bytes == null ? 'Choose logo' : 'Change logo',
                    Icons.upload_rounded, _choose, AppColors.primary),
                if (bytes != null)
                  _btn('Remove', Icons.delete_outline_rounded,
                      () => svc.remove(), AppColors.red),
              ]),
            ]),
          ),
        ]),
      );
    });
  }

  Widget _btn(String t, IconData i, VoidCallback onTap, Color c) =>
      GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: c.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: c.withOpacity(0.4)),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(i, size: 15, color: c),
            const SizedBox(width: 6),
            Text(t,
                style: TextStyle(
                    color: c, fontSize: 12, fontWeight: FontWeight.w700)),
          ]),
        ),
      );
}
