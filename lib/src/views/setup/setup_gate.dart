// lib/src/views/setup/setup_gate.dart
//
// Sits between the licence check and the real app:
//   settings still loading → spinner
//   setup not done yet     → first-run Setup Wizard
//   setup done             → AuthGate (create owner / login) → AppShell

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:posora/src/controllers/settings_controller.dart';
import 'package:posora/src/theme/ai_app_theme.dart';
import 'package:posora/src/views/auth/auth_gate.dart';
import 'package:posora/src/views/setup/setup_wizard_screen.dart';

class SetupGate extends StatelessWidget {
  const SetupGate({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Get.find<SettingsController>();
    return Obx(() {
      if (!s.settingsLoaded.value) {
        return Scaffold(
          backgroundColor: C.bg,
          body: const Center(
              child: CircularProgressIndicator(color: AppColors.primary)),
        );
      }
      if (!s.setupDone.value) return const SetupWizardScreen();
      return const AuthGate();
    });
  }
}
