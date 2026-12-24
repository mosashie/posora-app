// lib/src/views/auth/auth_gate.dart
//
// Sits between the setup wizard and the real app:
//   still checking       → spinner
//   no users yet         → create the Super Admin (+ recovery code)
//   nobody logged in     → login screen
//   logged in            → AppShell

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:posora/src/controllers/auth/auth_controller.dart';
import 'package:posora/src/theme/ai_app_theme.dart';
import 'package:posora/src/views/auth/create_owner_screen.dart';
import 'package:posora/src/views/auth/login_screen.dart';
import 'package:posora/src/views/home/app_shall.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = Get.isRegistered<AuthController>()
        ? Get.find<AuthController>()
        : Get.put(AuthController(), permanent: true);
    return Obx(() {
      if (!auth.ready.value) {
        return Scaffold(
          backgroundColor: C.bg,
          body: const Center(
              child: CircularProgressIndicator(color: AppColors.primary)),
        );
      }
      if (!auth.hasUsers.value) return const CreateOwnerScreen();
      if (auth.currentUser.value == null) return const LoginScreen();
      return const AppShell();
    });
  }
}
