import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/app.dart';
import 'package:mosaic/app/module_list.dart';
import 'package:mosaic/core/log/log.dart';
import 'package:mosaic/core/module/module_registry.dart';
import 'package:mosaic/core/services/app_paths.dart';
import 'package:mosaic/core/services/settings/key_value_store.dart';
import 'package:mosaic/core/services/settings/settings.dart';
import 'package:mosaic/design/theme/font_licenses.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  setupLogging();
  registerFontLicenses();

  // 启动前准备好：设置（一次性读进内存）、数据目录、模块清单
  final store = await SharedPrefsKeyValueStore.open();
  final paths = await AppPaths.resolve();
  final registry = ModuleRegistry(builtInModules());

  runApp(
    ProviderScope(
      overrides: [
        keyValueStoreProvider.overrideWithValue(store),
        appPathsProvider.overrideWithValue(paths),
        moduleRegistryProvider.overrideWithValue(registry),
      ],
      child: const MosaicApp(),
    ),
  );
}
