import 'package:get/get_core/src/get_main.dart';
import 'package:posora/db/database_services.dart';
import 'package:posora/src/controllers/settings_controller.dart';
import 'package:posora/src/utils/scanner_services.dart';

import 'src/imports/core_imports.dart';
import 'src/imports/packages_imports.dart';
import 'src/app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // No Firebase any more — licensing and everything else is local SQLite.
  await DatabaseService.instance.init();
  await Get.putAsync(() async => ScannerService());
  Get.put(SettingsController(), permanent: true);

  runApp(const App());
}
