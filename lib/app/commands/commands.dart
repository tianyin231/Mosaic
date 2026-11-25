import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/shell/shell_destinations.dart';
import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/core/module/module_providers.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/appearance.dart';
import 'package:mosaic/l10n/l10n.dart';

/// 现在能用的全部命令：外壳自己的（打开每个模块、切换深色）+ 打开着的模块提供的。
///
/// [context] 只用来取名字（模块标题）；命令执行时拿到的是 App 最外层导航栈的 context。
List<AppCommand> collectCommands(BuildContext context, WidgetRef ref) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  final l10n = context.l10n;
  return [
    // 打开每个模块（按导航顺序）
    for (final m in ref.watch(navModulesProvider))
      AppCommand(
        id: 'shell.open.${m.id}',
        title: l10n.common_openModule(m.title(context)),
        icon: m.icon,
        keywords: [m.id],
        shortcut: m.openShortcut,
        run: (context) => context.go(
          m.routes.whereType<GoRoute>().firstOrNull?.path ?? '/${m.id}',
        ),
      ),
    AppCommand(
      id: 'shell.toggleDark',
      title: dark ? l10n.shell_switchToLight : l10n.shell_switchToDark,
      icon: dark ? AppIcons.sun : AppIcons.moon,
      keywords: [
        'dark',
        'light',
        'theme',
        ...l10n.shell_themeKeywords.split(' '),
      ],
      run: (context) => ProviderScope.containerOf(context)
          .read(appearanceProvider.notifier)
          .update(
            (s) =>
                s.copyWith(themeMode: dark ? ThemeMode.light : ThemeMode.dark),
          ),
    ),
    for (final m in ref.watch(enabledModulesProvider))
      for (final c in m.commands(context))
        AppCommand(
          id: '${m.id}.${c.id}',
          title: c.title,
          icon: c.icon,
          keywords: c.keywords,
          shortcut: c.shortcut,
          shortcutInTextField: c.shortcutInTextField,
          shortcutEnabled: c.shortcutEnabled,
          run: c.run,
        ),
  ];
}
