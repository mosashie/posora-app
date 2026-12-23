import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:posora/src/imports/imports.dart';

class CreateAccountController extends GetxController {
  final formKey = GlobalKey<FormState>();

  final adminNameController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();

  bool obscurePassword = true;
  bool obscureConfirmPassword = true;
  bool isLoading = false;

  void togglePassword() {
    obscurePassword = !obscurePassword;
    update();
  }

  void toggleConfirmPassword() {
    obscureConfirmPassword = !obscureConfirmPassword;
    update();
  }

  Future<void> createAccount() async {
    if (!formKey.currentState!.validate()) return;

    isLoading = true;
    update();

    await Future.delayed(const Duration(seconds: 2));

    isLoading = false;
    update();

    Get.toNamed(AppRoutes.home);

    Get.snackbar(
      "Success",
      "Admin account created successfully",
      backgroundColor: Colors.green,
      colorText: Colors.white,
      snackPosition: SnackPosition.BOTTOM,
    );
  }

  @override
  void onClose() {
    adminNameController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    super.onClose();
  }
}
