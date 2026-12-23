/// Centralized route name constants for named Navigator routes.
///
/// Use these constants with `Navigator.pushNamed(context, AppRoutes.onboarding)`
/// instead of inline strings to prevent typos and ease refactoring.
abstract final class AppRoutes {
  AppRoutes._();

  static const String splash = '/splash';
  static const String desktop_splash_screen = "/desktop-splash-screen";
  static const String home = '/';
  static const String onboarding = '/onboarding';
  static const String login = '/login';
  static const String createAccount = '/createAccount';
  static const String setupStoreName = "/setupStoreName";
  static const String forgotPassword = '/forgot-password';
}
