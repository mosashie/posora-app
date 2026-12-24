import 'package:posora/src/imports/imports.dart';
import 'package:posora/src/routing/app_routes.dart';
import 'package:posora/src/views/auth/create_account_screen.dart';

import 'package:posora/src/views/auth/login_screen.dart';
import 'package:posora/src/views/desktop_splash_screen.dart'
    show DesktopSplashScreen;

import 'package:posora/src/views/onboarding/onboarding_page.dart';
import 'package:posora/src/views/setup/setup_gate.dart';

class AppRouter {
  static List<GetPage> get getPages => [
        GetPage(
          name: AppRoutes.splash,
          page: () => const DesktopSplashScreen(
            // licence OK → first-run setup (once) → the app
            nextScreen: SetupGate(),
          ),
        ),
        GetPage(
            name: AppRoutes.createAccount,
            page: () => CreateAccountScreen(),
            transition: Transition.fadeIn),
        GetPage(
            name: AppRoutes.setupStoreName,
            page: () => SetupStoreScreen(),
            transition: Transition.circularReveal),
        GetPage(name: AppRoutes.home, page: () => const SetupGate()),
      ];
}
