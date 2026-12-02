import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/core/platform/shortcuts.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/settings/ui/pages/licenses_page.dart';
import 'package:mosaic/modules/settings/ui/pages/plugin_detail_page.dart';
import 'package:mosaic/modules/settings/ui/pages/plugin_logs_page.dart';
import 'package:mosaic/modules/settings/ui/pages/plugins_page.dart';
import 'package:mosaic/modules/settings/ui/pages/settings_page.dart';

/// 设置模块（docs/modules/settings.md）：外观、背景与透明、插件管理、关于。
///
/// 核心模块，不能关闭；在导航里固定在最下面。
class SettingsModule extends AppModule {
  const SettingsModule();

  @override
  String get id => 'settings';

  @override
  String title(BuildContext context) => context.l10n.settings_title;

  @override
  String? description(BuildContext context) =>
      context.l10n.settings_description;

  @override
  IconData get icon => AppIcons.gearSix;

  @override
  IconData get selectedIcon => AppIcons.gearSixFill;

  @override
  bool get canDisable => false;

  @override
  NavPin get navPin => NavPin.bottom;

  /// Ctrl+,（⌘,）打开设置：和大多数桌面软件一样
  @override
  SingleActivator? get openShortcut =>
      AppShortcuts.primary(LogicalKeyboardKey.comma);

  @override
  List<RouteBase> get routes => [
    GoRoute(
      path: '/settings',
      builder: (context, state) => const SettingsPage(),
      routes: [
        GoRoute(
          path: 'licenses',
          builder: (context, state) => const LicensesPage(),
        ),
        GoRoute(
          path: 'plugins',
          builder: (context, state) => const PluginsPage(),
          routes: [
            GoRoute(
              path: ':pluginId',
              builder: (context, state) =>
                  PluginDetailPage(pluginId: state.pathParameters['pluginId']!),
              routes: [
                GoRoute(
                  path: 'logs',
                  builder: (context, state) => PluginLogsPage(
                    pluginId: state.pathParameters['pluginId']!,
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    ),
  ];
}
