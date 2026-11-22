import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/app.dart';
import 'package:mosaic/app/dev/gallery_page.dart';
import 'package:mosaic/app/module_list.dart';
import 'package:mosaic/core/dev/dev_tools.dart';
import 'package:mosaic/core/log/log.dart';
import 'package:mosaic/core/module/module_registry.dart';
import 'package:mosaic/core/platform/platform_info.dart';
import 'package:mosaic/core/platform/window/desktop_window.dart';
import 'package:mosaic/core/platform/window/native_desktop_window.dart';
import 'package:mosaic/core/services/app_paths.dart';
import 'package:mosaic/core/services/settings/key_value_store.dart';
import 'package:mosaic/core/services/settings/settings.dart';
import 'package:mosaic/design/theme/font_licenses.dart';
import 'package:mosaic/modules/demo/demo_module.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  setupLogging();
  registerFontLicenses();
  // P2-1 技术验证（spike 分支）：示例模块只在调试版里有
  if (kDebugMode) await DemoModule.initAudioSpike();

  // 启动前准备好：设置（一次性读进内存）、数据目录、模块清单
  final store = await SharedPrefsKeyValueStore.open();
  final paths = await AppPaths.resolve();
  final registry = ModuleRegistry(builtInModules());

  // 电脑上：隐藏系统标题栏、恢复上次的窗口位置和大小，然后显示窗口
  DesktopWindow? window;
  if (PlatformInfo.isDesktop) {
    window = await NativeDesktopWindow.setUp(
      SettingsService(store).scope('shell'),
    );
  }

  runApp(
    ProviderScope(
      overrides: [
        keyValueStoreProvider.overrideWithValue(store),
        appPathsProvider.overrideWithValue(paths),
        moduleRegistryProvider.overrideWithValue(registry),
        desktopWindowProvider.overrideWithValue(window),
        // 开发用的页面只在调试版里有（设置「关于」里打开）
        if (kDebugMode)
          devToolsProvider.overrideWithValue([
            DevTool(label: '组件预览', builder: (_) => const GalleryPage()),
          ]),
      ],
      child: const MosaicApp(),
    ),
  );
}
