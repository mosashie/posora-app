import 'dart:math' as math;
import 'package:flutter/material.dart';

import 'package:posora/file_active/license_router.dart';
import 'package:posora/file_active/license_service.dart';

class DesktopSplashScreen extends StatefulWidget {
  final Widget nextScreen;

  const DesktopSplashScreen({
    super.key,
    required this.nextScreen,
  });

  @override
  State<DesktopSplashScreen> createState() => _DesktopSplashScreenState();
}

class _DesktopSplashScreenState extends State<DesktopSplashScreen>
    with TickerProviderStateMixin {
  late AnimationController _logoController;
  late AnimationController _glowController;
  late AnimationController _contentController;
  late AnimationController _progressController;
  late AnimationController _orbController;

  late Animation<double> _logoScale;
  late Animation<double> _logoOpacity;
  late Animation<double> _contentOpacity;
  late Animation<Offset> _contentSlide;
  late Animation<double> _progress;

  @override
  void initState() {
    super.initState();

    // ---------------------------------------------------------
    // LOGO ANIMATION
    // ---------------------------------------------------------

    _logoController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );

    _logoScale = Tween<double>(
      begin: 0.65,
      end: 1.0,
    ).animate(
      CurvedAnimation(
        parent: _logoController,
        curve: Curves.easeOutBack,
      ),
    );

    _logoOpacity = Tween<double>(
      begin: 0,
      end: 1,
    ).animate(
      CurvedAnimation(
        parent: _logoController,
        curve: Curves.easeOut,
      ),
    );

    // ---------------------------------------------------------
    // GLOW
    // ---------------------------------------------------------

    _glowController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);

    // ---------------------------------------------------------
    // CONTENT
    // ---------------------------------------------------------

    _contentController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );

    _contentOpacity = CurvedAnimation(
      parent: _contentController,
      curve: Curves.easeOut,
    );

    _contentSlide = Tween<Offset>(
      begin: const Offset(0, 0.15),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _contentController,
        curve: Curves.easeOutCubic,
      ),
    );

    // ---------------------------------------------------------
    // PROGRESS
    // ---------------------------------------------------------

    _progressController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2500),
    );

    _progress = CurvedAnimation(
      parent: _progressController,
      curve: Curves.easeInOut,
    );

    // ---------------------------------------------------------
    // ORBIT
    // ---------------------------------------------------------

    _orbController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
    )..repeat();

    _startAnimation();
  }

  Future<void> _startAnimation() async {
    _logoController.forward();

    // Kick off the license check now, in parallel with the animation below.
    // A local SQLite read finishes in a few milliseconds, so this adds no
    // extra wait for the common case (an already-active license) — it's
    // done well before the fixed animation delays below finish.
    final licenseCheck = LicenseService.instance.load();

    await Future.delayed(
      const Duration(milliseconds: 450),
    );

    if (!mounted) return;

    _contentController.forward();
    _progressController.forward();

    await Future.delayed(
      const Duration(milliseconds: 2700),
    );

    if (!mounted) return;

    final licenseState = await licenseCheck;
    final destination = resolveLicenseScreen(licenseState, widget.nextScreen);

    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (_, animation, __) => destination,
        transitionDuration: const Duration(milliseconds: 500),
        transitionsBuilder: (_, animation, __, child) {
          return FadeTransition(
            opacity: animation,
            child: child,
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _logoController.dispose();
    _glowController.dispose();
    _contentController.dispose();
    _progressController.dispose();
    _orbController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F1117),
      body: Stack(
        children: [
          // =====================================================
          // BACKGROUND
          // =====================================================

          Positioned.fill(
            child: CustomPaint(
              painter: _DesktopBackgroundPainter(
                animation: _orbController.value,
              ),
            ),
          ),

          // =====================================================
          // MAIN CARD
          // =====================================================

          Center(
            child: Container(
              width: 620,
              height: 390,
              decoration: BoxDecoration(
                color: const Color(0xFF161B27),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: const Color(0xFF2A3347),
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.35),
                    blurRadius: 40,
                    spreadRadius: 5,
                  ),
                  BoxShadow(
                    color: const Color(0xFF4F6EF7).withOpacity(0.05),
                    blurRadius: 80,
                    spreadRadius: 10,
                  ),
                ],
              ),
              child: Stack(
                children: [
                  // =================================================
                  // TOP RIGHT DECORATION
                  // =================================================

                  Positioned(
                    top: -70,
                    right: -70,
                    child: Container(
                      width: 180,
                      height: 180,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            const Color(0xFF4F6EF7).withOpacity(0.12),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),

                  // =================================================
                  // CONTENT
                  // =================================================

                  Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // -------------------------------------------------
                        // LOGO
                        // -------------------------------------------------

                        AnimatedBuilder(
                          animation: Listenable.merge([
                            _logoController,
                            _glowController,
                            _orbController,
                          ]),
                          builder: (context, child) {
                            return Opacity(
                              opacity: _logoOpacity.value,
                              child: Transform.scale(
                                scale: _logoScale.value,
                                child: SizedBox(
                                  width: 130,
                                  height: 130,
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      // Glow
                                      Container(
                                        width:
                                            125 + (_glowController.value * 15),
                                        height:
                                            125 + (_glowController.value * 15),
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          boxShadow: [
                                            BoxShadow(
                                              color: const Color(0xFF4F6EF7)
                                                  .withOpacity(
                                                0.10 +
                                                    (_glowController.value *
                                                        0.08),
                                              ),
                                              blurRadius: 40,
                                              spreadRadius: 5,
                                            ),
                                          ],
                                        ),
                                      ),

                                      // Logo container
                                      Container(
                                        width: 105,
                                        height: 105,
                                        padding: const EdgeInsets.all(18),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF0F1117),
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: const Color(0xFF2A3347),
                                            width: 1,
                                          ),
                                        ),
                                        child: Image.asset(
                                          // CHANGE YOUR LOGO HERE
                                          'assets/logo.png',

                                          fit: BoxFit.contain,
                                        ),
                                      ),

                                      // Orbit dot
                                      Transform.rotate(
                                        angle:
                                            _orbController.value * math.pi * 2,
                                        child: Transform.translate(
                                          offset: const Offset(62, 0),
                                          child: Container(
                                            width: 7,
                                            height: 7,
                                            decoration: const BoxDecoration(
                                              color: Color(0xFF00C896),
                                              shape: BoxShape.circle,
                                              boxShadow: [
                                                BoxShadow(
                                                  color: Color(0xFF00C896),
                                                  blurRadius: 12,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),

                        const SizedBox(height: 18),

                        // -------------------------------------------------
                        // APP NAME
                        // -------------------------------------------------

                        FadeTransition(
                          opacity: _contentOpacity,
                          child: SlideTransition(
                            position: _contentSlide,
                            child: Column(
                              children: [
                                const Text(
                                  'POSORA',
                                  style: TextStyle(
                                    color: Color(0xFFE8EAF0),
                                    fontSize: 30,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 4,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                const Text(
                                  'SMART BUSINESS • SIMPLIFIED',
                                  style: TextStyle(
                                    color: Color(0xFF8B95A8),
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 2,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(height: 25),

                        // -------------------------------------------------
                        // PROGRESS
                        // -------------------------------------------------

                        FadeTransition(
                          opacity: _contentOpacity,
                          child: AnimatedBuilder(
                            animation: _progressController,
                            builder: (context, child) {
                              return Column(
                                children: [
                                  SizedBox(
                                    width: 220,
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(20),
                                      child: LinearProgressIndicator(
                                        value: _progress.value,
                                        minHeight: 3,
                                        backgroundColor:
                                            const Color(0xFF2A3347),
                                        valueColor:
                                            const AlwaysStoppedAnimation(
                                          Color(0xFF4F6EF7),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 9),
                                  const Text(
                                    'Preparing your workspace...',
                                    style: TextStyle(
                                      color: Color(0xFF4A5568),
                                      fontSize: 10,
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),

                  // =================================================
                  // FOOTER
                  // =================================================

                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 20,
                    child: FadeTransition(
                      opacity: _contentOpacity,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text(
                            'MELLITRON TECH',
                            style: TextStyle(
                              color: Color(0xFF8B95A8),
                              fontSize: 9,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 1.2,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Container(
                            width: 3,
                            height: 3,
                            decoration: const BoxDecoration(
                              color: Color(0xFF4F6EF7),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 14),
                          const Text(
                            '+92 344 2324952',
                            style: TextStyle(
                              color: Color(0xFF4F6EF7),
                              fontSize: 9,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Container(
                            width: 3,
                            height: 3,
                            decoration: const BoxDecoration(
                              color: Color(0xFF4F6EF7),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 14),
                          const Text(
                            'modistoemail@gmail.com',
                            style: TextStyle(
                              color: Color(0xFF8B95A8),
                              fontSize: 9,
                            ),
                          ),
                        ],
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
  }
}

// =============================================================
// BACKGROUND PAINTER
// =============================================================

class _DesktopBackgroundPainter extends CustomPainter {
  final double animation;

  _DesktopBackgroundPainter({
    required this.animation,
  });

  @override
  void paint(
    Canvas canvas,
    Size size,
  ) {
    final paint = Paint();

    // Main blue glow
    paint.shader = RadialGradient(
      colors: [
        const Color(0xFF4F6EF7).withOpacity(0.06),
        Colors.transparent,
      ],
    ).createShader(
      Rect.fromCircle(
        center: Offset(
          size.width * 0.5,
          size.height * 0.45,
        ),
        radius: 450,
      ),
    );

    canvas.drawCircle(
      Offset(
        size.width * 0.5,
        size.height * 0.45,
      ),
      450,
      paint,
    );

    paint.shader = null;

    // Small background dots
    for (int i = 0; i < 25; i++) {
      final x = ((i * 127) % size.width.toInt()).toDouble();

      final y = ((i * 91 + animation * size.height * 0.12) % size.height);

      paint.color = const Color(0xFF4F6EF7).withOpacity(0.025);

      canvas.drawCircle(
        Offset(x, y),
        1.2,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(
    covariant _DesktopBackgroundPainter oldDelegate,
  ) {
    return oldDelegate.animation != animation;
  }
}
