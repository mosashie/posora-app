// lib/file_active/license_router.dart
//
// Given a license state, which screen do we show?

import 'package:flutter/material.dart';

import 'license_models.dart';
import 'clock_error_screen.dart';
import 'key_screen.dart';

Widget resolveLicenseScreen(LicenseState state, Widget nextScreen) {
  switch (state.stage) {
    case LicenseStage.clockTampered:
      return ClockErrorScreen(nextScreen: nextScreen);
    case LicenseStage.expired:
      return KeyScreen(nextScreen: nextScreen);
    case LicenseStage.active:
    case LicenseStage.loading:
      return nextScreen;
  }
}

void navigateToResolved(
  BuildContext context,
  LicenseState state,
  Widget nextScreen,
) {
  Navigator.of(context).pushReplacement(
    PageRouteBuilder(
      pageBuilder: (_, animation, __) =>
          resolveLicenseScreen(state, nextScreen),
      transitionDuration: const Duration(milliseconds: 400),
      transitionsBuilder: (_, animation, __, child) =>
          FadeTransition(opacity: animation, child: child),
    ),
  );
}
