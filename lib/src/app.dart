import 'package:get/get.dart';
import 'package:posora/src/controllers/settings_controller.dart';
import 'package:posora/src/imports/core_imports.dart';
import 'package:posora/src/theme/ai_app_theme.dart';
import 'package:posora/src/views/desktop_splash_screen.dart';
import 'package:posora/src/views/home/app_shall.dart';
import 'package:posora/src/views/home/dashboard_screen.dart';
import 'package:posora/src/views/pos/pos_screen.dart';
import 'package:posora/src/views/product/product_screen.dart';
import 'package:posora/src/views/splash_screen.dart';

import 'imports/imports.dart';

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    return ScreenUtilInit(
      designSize: const Size(375, 812),
      minTextAdapt: true,
      builder: (context, child) {
        // GetBuilder listens to SettingsController.update()
        // called inside setTheme() — rebuilds entire MaterialApp
        return GetBuilder<SettingsController>(
          // No init — uses the instance registered in main() before runApp
          builder: (settings) {
            final isDark = settings.themeMode.value == AppThemeMode.dark;
            return GetMaterialApp(
              title: 'posora',
              debugShowCheckedModeBanner: false,
              theme: buildLightTheme(primaryColorHex: '#24389e'),
              darkTheme: buildDarkTheme(primaryColorHex: '#24389e'),
              themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
              getPages: AppRouter.getPages,
              initialRoute: AppRoutes.splash,
            );
          },
        );
      },
    );
  }
}
