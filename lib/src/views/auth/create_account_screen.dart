import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:posora/src/controllers/auth/create_account_controller.dart';

class CreateAccountScreen extends StatefulWidget {
  const CreateAccountScreen({super.key});

  @override
  State<CreateAccountScreen> createState() => _CreateAccountScreenState();
}

class _CreateAccountScreenState extends State<CreateAccountScreen>
    with TickerProviderStateMixin {
  late AnimationController animationController;

  late Animation<double> fadeAnimation;
  late Animation<Offset> slideAnimation;

  static const background = Color(0xFF0F1117);
  static const sidebar = Color(0xFF161B27);

  @override
  void initState() {
    super.initState();

    Get.put(CreateAccountController());

    animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    fadeAnimation = Tween<double>(
      begin: 0,
      end: 1,
    ).animate(
      CurvedAnimation(
        parent: animationController,
        curve: Curves.easeInOut,
      ),
    );

    slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: animationController,
        curve: Curves.easeOutExpo,
      ),
    );

    animationController.forward();
  }

  @override
  void dispose() {
    animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GetBuilder<CreateAccountController>(
      builder: (controller) {
        return Scaffold(
          backgroundColor: background,
          body: Stack(
            children: [
              /// TOP GLOW
              Positioned(
                top: -140,
                right: -140,
                child: Container(
                  height: 320,
                  width: 320,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.blueAccent.withOpacity(.10),
                  ),
                ),
              ),

              /// BOTTOM GLOW
              Positioned(
                bottom: -160,
                left: -160,
                child: Container(
                  height: 340,
                  width: 340,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.cyanAccent.withOpacity(.06),
                  ),
                ),
              ),

              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 26,
                    vertical: 24,
                  ),
                  child: Column(
                    children: [
                      /// LOGO TOP
                      Align(
                        alignment: Alignment.topRight,
                        child: FadeTransition(
                          opacity: fadeAnimation,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: sidebar,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: Colors.white.withOpacity(.06),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  height: 12,
                                  width: 12,
                                  decoration: const BoxDecoration(
                                    color: Colors.greenAccent,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                const Text(
                                  "POSORA",
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 1.2,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                      Expanded(
                        child: Center(
                          child: SlideTransition(
                            position: slideAnimation,
                            child: FadeTransition(
                              opacity: fadeAnimation,
                              child: Container(
                                constraints: const BoxConstraints(
                                  maxWidth: 520,
                                ),
                                padding: const EdgeInsets.all(34),
                                decoration: BoxDecoration(
                                  color: sidebar,
                                  borderRadius: BorderRadius.circular(32),
                                  border: Border.all(
                                    color: Colors.white.withOpacity(.05),
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(.30),
                                      blurRadius: 40,
                                      offset: const Offset(0, 16),
                                    ),
                                  ],
                                ),
                                child: Form(
                                  key: controller.formKey,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      /// LOGO ICON
                                      TweenAnimationBuilder<double>(
                                        tween: Tween(
                                          begin: .7,
                                          end: 1,
                                        ),
                                        duration: const Duration(
                                          milliseconds: 1000,
                                        ),
                                        curve: Curves.elasticOut,
                                        builder: (context, value, child) {
                                          return Transform.scale(
                                            scale: value,
                                            child: child,
                                          );
                                        },
                                        child: Container(
                                          height: 92,
                                          width: 92,
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(
                                              28,
                                            ),
                                            gradient: LinearGradient(
                                              colors: [
                                                Colors.blueAccent,
                                                Colors.cyan,
                                              ],
                                            ),
                                          ),
                                          child: const Icon(
                                            Icons.admin_panel_settings_rounded,
                                            color: Colors.white,
                                            size: 46,
                                          ),
                                        ),
                                      ),

                                      const SizedBox(height: 28),

                                      const Text(
                                        "Create Admin Account",
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 30,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),

                                      const SizedBox(height: 10),

                                      Text(
                                        "Secure your POS dashboard with admin credentials.",
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color: Colors.white.withOpacity(.6),
                                          fontSize: 15,
                                          height: 1.5,
                                        ),
                                      ),

                                      const SizedBox(height: 34),

                                      /// ADMIN NAME
                                      buildInputField(
                                        hint: "Enter admin name",
                                        icon: Icons.person,
                                        controller:
                                            controller.adminNameController,
                                        validator: (value) {
                                          if (value!.isEmpty) {
                                            return "Admin name required";
                                          }
                                          return null;
                                        },
                                      ),

                                      const SizedBox(height: 18),

                                      /// PASSWORD
                                      buildInputField(
                                        hint: "Enter password",
                                        icon: Icons.lock_outline,
                                        controller:
                                            controller.passwordController,
                                        obscureText: controller.obscurePassword,
                                        suffix: IconButton(
                                          onPressed: controller.togglePassword,
                                          icon: Icon(
                                            controller.obscurePassword
                                                ? Icons.visibility_off
                                                : Icons.visibility,
                                            color: Colors.white54,
                                          ),
                                        ),
                                        validator: (value) {
                                          if (value!.isEmpty) {
                                            return "Password required";
                                          }
                                          if (value.length < 6) {
                                            return "Minimum 6 characters";
                                          }
                                          return null;
                                        },
                                      ),

                                      const SizedBox(height: 18),

                                      /// CONFIRM PASSWORD
                                      buildInputField(
                                        hint: "Confirm password",
                                        icon: Icons.lock_reset,
                                        controller: controller
                                            .confirmPasswordController,
                                        obscureText:
                                            controller.obscureConfirmPassword,
                                        suffix: IconButton(
                                          onPressed:
                                              controller.toggleConfirmPassword,
                                          icon: Icon(
                                            controller.obscureConfirmPassword
                                                ? Icons.visibility_off
                                                : Icons.visibility,
                                            color: Colors.white54,
                                          ),
                                        ),
                                        validator: (value) {
                                          if (value !=
                                              controller
                                                  .passwordController.text) {
                                            return "Passwords do not match";
                                          }
                                          return null;
                                        },
                                      ),

                                      const SizedBox(height: 28),

                                      /// BUTTON
                                      SizedBox(
                                        width: double.infinity,
                                        height: 58,
                                        child: ElevatedButton(
                                          onPressed: controller.isLoading
                                              ? null
                                              : controller.createAccount,
                                          style: ElevatedButton.styleFrom(
                                            elevation: 0,
                                            backgroundColor: Colors.blueAccent,
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(
                                                18,
                                              ),
                                            ),
                                          ),
                                          child: controller.isLoading
                                              ? const SizedBox(
                                                  height: 24,
                                                  width: 24,
                                                  child:
                                                      CircularProgressIndicator(
                                                    color: Colors.white,
                                                    strokeWidth: 2.4,
                                                  ),
                                                )
                                              : const Text(
                                                  "Create Account",
                                                  style: TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 16,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget buildInputField({
    required String hint,
    required IconData icon,
    required TextEditingController controller,
    Widget? suffix,
    bool obscureText = false,
    String? Function(String?)? validator,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Colors.white.withOpacity(.05),
        ),
      ),
      child: TextFormField(
        controller: controller,
        obscureText: obscureText,
        validator: validator,
        style: const TextStyle(
          color: Colors.white,
        ),
        decoration: InputDecoration(
          border: InputBorder.none,
          hintText: hint,
          hintStyle: TextStyle(
            color: Colors.white.withOpacity(.35),
          ),
          prefixIcon: Icon(
            icon,
            color: Colors.white54,
          ),
          suffixIcon: suffix,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 20,
          ),
        ),
      ),
    );
  }
}
