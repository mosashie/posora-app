import 'package:get/get_core/src/get_main.dart';
import 'package:get/get.dart';
import 'package:posora/db/database_helper.dart';
import 'package:posora/db/database_services.dart';
import 'package:posora/lan/lan_config.dart';
import 'package:posora/lan/lan_server.dart';
import 'package:posora/src/views/lan/lan_boot_error_app.dart';
import 'package:posora/src/controllers/settings_controller.dart';
import 'package:posora/src/utils/scanner_services.dart';

import 'src/imports/core_imports.dart';
import 'src/imports/packages_imports.dart';
import 'src/app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // How this PC takes part in a shop network (alone / main PC / extra PC).
  await LanConfig.instance.load();
  await _boot();
}

/// Opens the database and starts the app. An extra PC that cannot reach the
/// main PC shows a "cannot reach the main PC" screen whose button calls this
/// again.
Future<void> _boot() async {
  try {
    // No Firebase any more — licensing and everything else is local SQLite.
    await DatabaseService.instance.init();

    if (LanConfig.instance.isHost) {
      LanServer.instance.storeName = () => Get.isRegistered<SettingsController>()
          ? Get.find<SettingsController>().businessName.value
          : 'Posora';
      await LanServer.instance.start(await DatabaseHelper.instance.database);
    }
  } catch (e) {
    if (LanConfig.instance.isClient) {
      runApp(LanBootErrorApp(error: e.toString(), onRetry: _boot));
      return;
    }
    rethrow;
  }

  if (!Get.isRegistered<ScannerService>()) {
    await Get.putAsync(() async => ScannerService());
  }
  if (!Get.isRegistered<SettingsController>()) {
    Get.put(SettingsController(), permanent: true);
  }

  runApp(const App());
}
