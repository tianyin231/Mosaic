import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/core/app_info.dart';
import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/core/module/module_layout.dart';
import 'package:mosaic/core/module/module_registry.dart';
import 'package:mosaic/core/module/plugin_logs.dart';
import 'package:mosaic/core/module/plugin_manager.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/empty_state.dart';
import 'package:mosaic/design/components/settings_rows.dart';
import 'package:mosaic/design/components/switch.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/settings/data/plugin_picker.dart';
import 'package:mosaic/modules/settings/ui/plugin_actions.dart';
import 'package:mosaic/modules/settings/ui/plugin_texts.dart';
import 'package:mosaic/modules/settings/ui/widgets/settings_sub_page.dart';

/// 插件详情：开关、信息（类型、版本、作者）、权限（脚本插件）、提供的功能、调试（脚本插件：日志、连接文件夹）、
/// 隐藏 / 恢复（原生）或卸载（脚本）。
///
/// 只读取插件的说明，**不会初始化插件**。
class PluginDetailPage extends ConsumerWidget {
  const PluginDetailPage({super.key, required this.pluginId});

  final String pluginId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final module = ref.watch(moduleRegistryProvider).byId(pluginId);
    if (module == null) {
      return SettingsSubPage(
        title: l10n.settings_plugins,
        children: [
          EmptyState(
            icon: AppIcons.squaresFour,
            title: l10n.settings_pluginNotFound,
            message: l10n.settings_pluginNotFoundMessage,
          ),
        ],
      );
    }
    return SettingsSubPage(
      title: module.title(context),
      subtitle: module.description(context),
      children: [
        _EnableGroup(module: module),
        _InfoGroup(info: module.pluginInfo),
        if (module.pluginInfo.kind == PluginKind.script)
          _PermissionsGroup(permissions: module.pluginInfo.permissions),
        _FeaturesGroup(module: module),
        if (module.pluginInfo.kind == PluginKind.script)
          _DebugGroup(module: module),
        // 原生插件跟着 App 编译、删不掉，只能隐藏；脚本插件是真的卸载
        if (module.pluginInfo.kind == PluginKind.script)
          _UninstallGroup(module: module)
        else if (module.canDisable)
          _HideGroup(module: module),
      ],
    );
  }
}

/// 开关。隐藏的插件是关着的，打开它就不再隐藏
class _EnableGroup extends ConsumerWidget {
  const _EnableGroup({required this.module});

  final AppModule module;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final title = module.title(context);
    if (!module.canDisable) {
      return SettingsGroup(
        children: [SettingsRow(label: l10n.settings_pluginAlwaysOn)],
      );
    }
    return SettingsGroup(
      children: [
        SettingsRow(
          label: l10n.settings_pluginEnable,
          description: l10n.settings_pluginEnableDescription,
          trailing: AppSwitch(
            value: ref.watch(moduleLayoutProvider).isEnabled(module.id),
            semanticLabel: l10n.settings_pluginSwitch(title),
            onChanged: (on) => unawaited(
              ref.read(moduleLayoutProvider.notifier).setEnabled(module.id, on),
            ),
          ),
        ),
      ],
    );
  }
}

/// 隐藏（原生插件的「卸载」）；已经隐藏时同一个位置是「恢复」，等于可以马上撤销。
///
/// 隐藏后**不要自动返回列表**：开关变化会让路由刷新，同一帧里又返回的话，
/// go_router 会拿返回之前的地址重新解析，把详情页又推回来
class _HideGroup extends ConsumerWidget {
  const _HideGroup({required this.module});

  final AppModule module;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final hidden = ref.watch(moduleLayoutProvider).isHidden(module.id);
    return SettingsGroup(
      children: [
        SettingsRow(
          label: hidden
              ? l10n.settings_pluginRestoreTitle
              : l10n.settings_pluginHideTitle,
          description: hidden
              ? l10n.settings_pluginRestoreDescription
              : l10n.settings_pluginHideDescription,
          trailing: AppButton(
            label: hidden
                ? l10n.settings_pluginRestore
                : l10n.settings_pluginHide,
            variant: hidden
                ? AppButtonVariant.primary
                : AppButtonVariant.destructive,
            onPressed: () => unawaited(
              ref
                  .read(moduleLayoutProvider.notifier)
                  .setHidden(module.id, !hidden),
            ),
          ),
        ),
      ],
    );
  }
}

/// 更新的办法和卸载（脚本插件）
class _UninstallGroup extends ConsumerWidget {
  const _UninstallGroup({required this.module});

  final AppModule module;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return SettingsGroup(
      children: [
        SettingsRow(
          label: l10n.settings_pluginHowToUpdate,
          description: l10n.settings_pluginHowToUpdateDescription,
        ),
        SettingsRow(
          label: l10n.settings_pluginUninstallRow,
          trailing: AppButton(
            label: l10n.settings_pluginUninstall,
            variant: AppButtonVariant.destructive,
            onPressed: () => unawaited(uninstallPlugin(context, ref, module)),
          ),
        ),
      ],
    );
  }
}

/// 调试：调试日志（P4-5a，有几条，点进去看）；电脑上还能连接文件夹（P4-5b）
class _DebugGroup extends ConsumerWidget {
  const _DebugGroup({required this.module});

  final AppModule module;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final t = context.tokens;
    final pluginId = module.id;
    final book = ref.watch(pluginLogBookProvider);
    final folder = ref.watch(pluginFoldersProvider)[pluginId];
    return SettingsGroup(
      title: l10n.settings_pluginDebug,
      children: [
        ListenableBuilder(
          listenable: book,
          builder: (context, _) => SettingsRow(
            label: l10n.settings_pluginLogs,
            description: l10n.settings_pluginLogsDescription,
            onTap: () => context.push('/settings/plugins/$pluginId/logs'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l10n.settings_pluginLogsCount(book.entries(pluginId).length),
                  style: t.text.callout.copyWith(color: t.colors.textSecondary),
                ),
                const SizedBox(width: AppSpacing.xs),
                Icon(
                  AppIcons.caretRight,
                  size: AppIconSizes.list,
                  color: t.colors.textTertiary,
                ),
              ],
            ),
          ),
        ),
        if (folder != null)
          SettingsRow(
            label: l10n.settings_pluginConnected,
            description: l10n.settings_pluginConnectedDescription(folder),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppButton(
                  label: l10n.settings_pluginReimport,
                  onPressed: () => unawaited(
                    reimportPluginFolder(context, ref, module, folder),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                AppButton(
                  label: l10n.settings_pluginDisconnect,
                  onPressed: () => unawaited(
                    ref.read(pluginManagerProvider).disconnect(pluginId),
                  ),
                ),
              ],
            ),
          )
        else if (ref.watch(canImportFolderProvider))
          SettingsRow(
            label: l10n.settings_pluginConnect,
            description: l10n.settings_pluginConnectDescription,
            trailing: AppButton(
              label: l10n.settings_pluginConnectButton,
              icon: AppIcons.folderOpen,
              onPressed: () =>
                  unawaited(connectPluginFolder(context, ref, module)),
            ),
          ),
      ],
    );
  }
}

class _InfoGroup extends StatelessWidget {
  const _InfoGroup({required this.info});

  final PluginInfo info;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = context.tokens;
    final kind = pluginKindText(context, info.kind);
    Widget value(String text) => Text(
      text,
      style: t.text.callout.copyWith(color: t.colors.textSecondary),
    );
    return SettingsGroup(
      title: l10n.settings_pluginInfo,
      children: [
        SettingsRow(
          label: l10n.settings_pluginKind,
          description: kind.description,
          trailing: value(kind.label),
        ),
        SettingsRow(
          label: l10n.settings_pluginVersion,
          trailing: value(info.version),
        ),
        SettingsRow(
          label: l10n.settings_pluginAuthor,
          trailing: value(info.author ?? AppInfo.name),
        ),
      ],
    );
  }
}

class _PermissionsGroup extends StatelessWidget {
  const _PermissionsGroup({required this.permissions});

  final Set<PluginPermission> permissions;

  @override
  Widget build(BuildContext context) {
    // 按枚举的先后排，和声明的先后无关
    final texts = [
      for (final p in PluginPermission.values)
        if (permissions.contains(p)) pluginPermissionText(context, p),
    ];
    return SettingsGroup(
      title: context.l10n.settings_pluginPermissions,
      children: [
        if (texts.isEmpty)
          SettingsRow(label: context.l10n.settings_pluginNoPermissions),
        for (final text in texts)
          SettingsRow(label: text.label, description: text.description),
      ],
    );
  }
}

class _FeaturesGroup extends StatelessWidget {
  const _FeaturesGroup({required this.module});

  final AppModule module;

  @override
  Widget build(BuildContext context) {
    final texts = pluginFeatureTexts(
      context,
      PluginFeatures.of(module, context),
    );
    return SettingsGroup(
      title: context.l10n.settings_pluginFeatures,
      children: [
        if (texts.isEmpty)
          SettingsRow(label: context.l10n.settings_pluginNoFeatures),
        for (final text in texts)
          SettingsRow(label: text.label, description: text.description),
      ],
    );
  }
}
