import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/app.dart';
import 'package:mosaic/app/dev/gallery_page.dart';
import 'package:mosaic/app/dev/media_lab_page.dart';
import 'package:mosaic/app/module_list.dart';
import 'package:mosaic/app/plugins/plugin_lab_page.dart';
import 'package:mosaic/app/plugins/plugin_module.dart';
import 'package:mosaic/app/plugins/plugin_store.dart';
import 'package:mosaic/core/dev/dev_tools.dart';
import 'package:mosaic/core/log/log.dart';
import 'package:mosaic/core/module/module_registry.dart';
import 'package:mosaic/core/platform/platform_info.dart';
import 'package:mosaic/core/platform/window/desktop_window.dart';
import 'package:mosaic/core/platform/window/native_desktop_window.dart';
import 'package:mosaic/core/services/app_paths.dart';
import 'package:mosaic/core/services/media/audio_focus.dart';
import 'package:mosaic/core/services/media/media_backend.dart';
import 'package:mosaic/core/services/media/media_player.dart';
import 'package:mosaic/core/services/media/media_session.dart';
import 'package:mosaic/core/services/settings/key_value_store.dart';
import 'package:mosaic/core/services/settings/settings.dart';
import 'package:mosaic/design/theme/font_licenses.dart';
import 'package:mosaic/l10n/l10n.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  setupLogging();
  registerFontLicenses();

  // 启动前准备好：设置（一次性读进内存）、数据目录、模块清单
  final store = await SharedPrefsKeyValueStore.open();
  final paths = await AppPaths.resolve();
  // 插件验证（spike/plugins）：装好的插件包装成模块，跟在内置模块后面。和内置模块撞名的跳过
  final plugins = PluginStore(
    Directory.fromUri(paths.root.uri.resolve('plugins/')),
  );
  final builtIn = builtInModules();
  final taken = {for (final m in builtIn) m.id, ...ModuleRegistry.reservedIds};
  final registry = ModuleRegistry([
    ...builtIn,
    for (final p in await plugins.loadAll())
      if (!taken.contains(p.manifest.id)) PluginModule(p),
  ]);

  // 播放引擎和系统媒体控制（ADR-0009）：不等系统那边准备好，播放器内核用到时才加载
  final media = MediaBackend.start(
    notificationChannelName: lookupAppLocalizations(appSupportedLocales.first)
        .shell_mediaChannelName,
  );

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
        pluginStoreProvider.overrideWithValue(plugins),
        desktopWindowProvider.overrideWithValue(window),
        mediaPlayerFactoryProvider.overrideWithValue(media.createPlayer),
        mediaSessionProvider.overrideWithValue(media.session),
        audioFocusProvider.overrideWithValue(media.focus),
        // 开发用的页面只在调试版里有（设置「关于」里打开）
        if (kDebugMode)
          devToolsProvider.overrideWithValue([
            DevTool(label: '组件预览', builder: (_) => const GalleryPage()),
            DevTool(label: '媒体引擎', builder: (_) => const MediaLabPage()),
            DevTool(label: '插件实验室', builder: (_) => const PluginLabPage()),
          ]),
      ],
      child: const MosaicApp(),
    ),
  );
}
