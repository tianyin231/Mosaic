import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/core/module/module_layout.dart';
import 'package:mosaic/core/module/module_registry.dart';
import 'package:mosaic/core/module/plugin_manager.dart';
import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/settings_rows.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/settings/data/plugin_picker.dart';
import 'package:mosaic/modules/settings/ui/plugin_actions.dart';
import 'package:mosaic/modules/settings/ui/widgets/plugin_list.dart';
import 'package:mosaic/modules/settings/ui/widgets/plugin_row.dart';
import 'package:mosaic/modules/settings/ui/widgets/settings_sub_page.dart';

/// 插件管理页（P4-1，ADR-0014）：所有插件在这一个地方管理。
///
/// 上面的按钮：导入压缩包；电脑上还有导入文件夹、新建插件（P4-5b）。
///
/// 从上到下：可以开关和排序的插件 → 核心插件（首页、设置，位置固定、不能关）→ 已隐藏的 → 读不出来的。
class PluginsPage extends ConsumerWidget {
  const PluginsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final registry = ref.watch(moduleRegistryProvider);
    final layout = ref.watch(moduleLayoutProvider);
    final controller = ref.read(moduleLayoutProvider.notifier);
    final broken = ref.watch(brokenPluginsProvider);

    final all = [for (final id in layout.order) ?registry.byId(id)];
    final hidden = [
      for (final m in all)
        if (layout.isHidden(m.id)) m,
    ];
    final listed = [
      for (final m in all)
        if (m.navPin == NavPin.none && !layout.isHidden(m.id)) m,
    ];
    final core = [
      for (final pin in [NavPin.top, NavPin.bottom])
        for (final m in all)
          if (m.navPin == pin) m,
    ];

    void open(String id) =>
        unawaited(context.push<void>('/settings/plugins/$id'));

    return SettingsSubPage(
      title: l10n.settings_plugins,
      // 手机上没有拖动把手（长按整行拖），说一声
      subtitle: context.tokens.formFactor == FormFactor.mobile
          ? l10n.settings_pluginsHintMobile
          : l10n.settings_pluginsHint,
      actions: [
        AppButton(
          label: l10n.settings_pluginImportZip,
          icon: AppIcons.fileZip,
          variant: AppButtonVariant.primary,
          onPressed: () => unawaited(importPluginZip(context, ref)),
        ),
        if (ref.watch(canImportFolderProvider)) ...[
          AppButton(
            label: l10n.settings_pluginImportFolder,
            icon: AppIcons.folderOpen,
            onPressed: () => unawaited(importPluginFolder(context, ref)),
          ),
          // 开发模式（P4-5b）：从模板生成，连接好文件夹
          AppButton(
            label: l10n.settings_pluginCreate,
            icon: AppIcons.plus,
            onPressed: () => unawaited(createPlugin(context, ref)),
          ),
        ],
      ],
      children: [
        if (listed.isNotEmpty)
          SettingsGroup(
            children: [
              PluginList(
                plugins: listed,
                isEnabled: layout.isEnabled,
                onToggle: (id, on) => unawaited(controller.setEnabled(id, on)),
                // 看不见的（固定的、隐藏的）留在原来的位置
                onReorder: (ids) =>
                    unawaited(controller.setOrder(layout.orderWith(ids))),
                onOpen: open,
              ),
            ],
          )
        else if (hidden.isNotEmpty)
          SettingsGroup(
            children: [SettingsRow(label: l10n.settings_pluginsEmpty)],
          ),
        if (core.isNotEmpty)
          SettingsGroup(
            title: l10n.settings_pluginsCore,
            children: [
              for (final m in core)
                PluginRow(module: m, onTap: () => open(m.id)),
            ],
          ),
        if (hidden.isNotEmpty)
          SettingsGroup(
            title: l10n.settings_pluginsHidden,
            children: [
              for (final m in hidden)
                PluginRow(
                  module: m,
                  onTap: () => open(m.id),
                  trailing: AppButton(
                    label: l10n.settings_pluginRestore,
                    onPressed: () =>
                        unawaited(controller.setHidden(m.id, false)),
                  ),
                ),
            ],
          ),
        if (broken.isNotEmpty)
          SettingsGroup(
            title: l10n.settings_pluginsBroken,
            children: [
              for (final b in broken)
                SettingsRow(
                  label: b.folder,
                  description: b.reason,
                  trailing: AppButton(
                    label: l10n.settings_pluginRemove,
                    variant: AppButtonVariant.destructive,
                    onPressed: () =>
                        unawaited(removeBrokenPlugin(context, ref, b)),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}
