import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/core/module/module_layout.dart';
import 'package:mosaic/core/module/module_registry.dart';
import 'package:mosaic/design/components/settings_rows.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/l10n/l10n.dart';

/// 设置页的「插件」分组：一行「管理插件」，点了进插件管理页。
class PluginsSection extends ConsumerWidget {
  const PluginsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final layout = ref.watch(moduleLayoutProvider);
    final listed = [
      for (final m in ref.watch(moduleRegistryProvider).modules)
        if (m.navPin == NavPin.none && !layout.isHidden(m.id)) m,
    ];
    return SettingsGroup(
      title: context.l10n.settings_plugins,
      children: [
        SettingsRow(
          label: context.l10n.settings_managePlugins,
          description: context.l10n.settings_pluginsSummary(
            listed.length,
            listed.where((m) => layout.isEnabled(m.id)).length,
          ),
          onTap: () => context.push('/settings/plugins'),
          trailing: Icon(
            AppIcons.caretRight,
            size: AppIconSizes.list,
            color: context.tokens.colors.textTertiary,
          ),
        ),
      ],
    );
  }
}
