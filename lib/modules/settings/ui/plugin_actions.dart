import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/core/log/log.dart';
import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/core/module/module_registry.dart';
import 'package:mosaic/core/module/plugin_manager.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/sheet.dart';
import 'package:mosaic/design/components/sheet_body.dart';
import 'package:mosaic/design/components/toast.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/settings/data/plugin_picker.dart';
import 'package:mosaic/modules/settings/ui/widgets/create_plugin_sheet.dart';
import 'package:mosaic/modules/settings/ui/widgets/plugin_install_sheet.dart';

final _log = appLogger('settings.plugins');

/// 外层的 context：弹窗、轻提示不跟着当前页面消失
BuildContext _stable(BuildContext context) =>
    Navigator.of(context, rootNavigator: true).context;

/// 选一个 zip 导入
Future<void> importPluginZip(BuildContext context, WidgetRef ref) {
  final l10n = context.l10n;
  final pick = ref.read(pickPluginZipProvider);
  return _import(context, ref, () async {
    final file = await pick(l10n.settings_pluginPickZip);
    if (file == null) return null;
    if ((file.length ?? 0) > PluginZip.maxBytes) {
      throw PluginImportException(l10n.settings_pluginZipTooBig);
    }
    return PluginZip(await file.read());
  });
}

/// 选一个文件夹导入（电脑上）
Future<void> importPluginFolder(BuildContext context, WidgetRef ref) {
  final l10n = context.l10n;
  final pick = ref.read(pickPluginFolderProvider);
  return _import(context, ref, () async {
    final path = await pick(l10n.settings_pluginPickFolder);
    return path == null ? null : PluginFolder(path);
  });
}

/// 开发模式：把插件连接到一个文件夹，以后文件一保存就自动重新装上（P4-5b）。
///
/// 选 → 检查是不是这个插件 → 给用户看 → 从这个文件夹装上 → 连接
Future<void> connectPluginFolder(
  BuildContext context,
  WidgetRef ref,
  AppModule module,
) {
  final l10n = context.l10n;
  final pick = ref.read(pickPluginFolderProvider);
  final manager = ref.read(pluginManagerProvider);
  String? path;
  return _import(
    context,
    ref,
    () async {
      path = await pick(l10n.settings_pluginPickConnectFolder);
      return path == null ? null : PluginFolder(path!);
    },
    expectId: module.id,
    afterInstall: () => manager.connect(module.id, path!),
    toast: l10n.settings_pluginConnectedToast(module.title(context)),
  );
}

/// 从连接的文件夹重新导入：要了新权限、自动刷新不装时，用户在这里看过再装
Future<void> reimportPluginFolder(
  BuildContext context,
  WidgetRef ref,
  AppModule module,
  String path,
) => _import(context, ref, () async => PluginFolder(path), expectId: module.id);

/// 选 → 检查 → 给用户看 → 装。
///
/// [expectId]：只能是这个插件（连接文件夹时）。[afterInstall]：装好以后再做的。
/// [toast]：装好以后的轻提示，默认说装在了哪里
Future<void> _import(
  BuildContext context,
  WidgetRef ref,
  Future<PluginSource?> Function() pick, {
  String? expectId,
  Future<void> Function()? afterInstall,
  String? toast,
}) async {
  final stable = _stable(context);
  final l10n = context.l10n;
  final manager = ref.read(pluginManagerProvider);
  final container = ProviderScope.containerOf(context, listen: false);
  try {
    final source = await pick();
    if (source == null) return;
    final candidate = await manager.inspect(source);
    if (expectId != null && candidate.id != expectId) {
      throw PluginImportException(
        l10n.settings_pluginFolderOtherPlugin(candidate.name, candidate.id),
      );
    }
    if (!stable.mounted) return;
    if (!await confirmPluginInstall(stable, candidate)) return;
    await manager.install(candidate);
    await afterInstall?.call();
    if (!stable.mounted) return;
    final module = container.read(moduleRegistryProvider).byId(candidate.id);
    AppToast.show(
      stable,
      toast ??
          (module == null
              ? l10n.settings_pluginInstalledToast(candidate.name)
              : _installedMessage(stable, candidate, module)),
      icon: AppIcons.checkCircle,
    );
  } on PluginImportException catch (e) {
    if (stable.mounted) await _showFailure(stable, e.message);
  } on Object catch (e, s) {
    _log.severe('导入插件失败', e, s);
    if (stable.mounted) await _showFailure(stable, l10n.settings_pluginOops);
  }
}

/// 装好以后在哪里：没有页面的插件不在导航里，不说清楚会以为没装上
String _installedMessage(
  BuildContext context,
  PluginCandidate candidate,
  AppModule module,
) {
  final l10n = context.l10n;
  if (candidate.installed != null) {
    return l10n.settings_pluginUpdatedToast(
      candidate.name,
      candidate.info.version,
    );
  }
  final f = PluginFeatures.of(module, context);
  final places = [
    if (f.page) l10n.settings_placeNav,
    if (f.homeWidgets.isNotEmpty) l10n.settings_placeHome,
    if (f.commands.isNotEmpty) l10n.settings_placeCommands,
  ];
  return places.isEmpty
      ? l10n.settings_pluginInstalledToast(candidate.name)
      : l10n.settings_pluginInstalledAtToast(
          candidate.name,
          places.join(' · '),
        );
}

Future<void> _showFailure(
  BuildContext context,
  String message, {
  String? title,
}) => showAppSheet<void>(
  context,
  builder: (context) => AppSheetBody(
    title: title ?? context.l10n.settings_pluginImportFailed,
    message: message,
    actions: [
      AppButton(
        label: context.l10n.common_close,
        onPressed: () => Navigator.of(context).pop(),
      ),
    ],
  ),
);

/// 问一句再卸载脚本插件，然后回到列表
Future<void> uninstallPlugin(
  BuildContext context,
  WidgetRef ref,
  AppModule module,
) async {
  final l10n = context.l10n;
  final stable = _stable(context);
  final manager = ref.read(pluginManagerProvider);
  final name = module.title(context);
  final deleteData = await showAppSheet<bool>(
    context,
    builder: (context) => AppSheetBody(
      title: l10n.settings_pluginUninstallTitle(name),
      message: l10n.settings_pluginUninstallMessage,
      actions: [
        AppButton(
          label: l10n.common_cancel,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          label: l10n.settings_pluginUninstallAll,
          variant: AppButtonVariant.destructive,
          onPressed: () => Navigator.of(context).pop(true),
        ),
        AppButton(
          label: l10n.settings_pluginUninstallKeep,
          variant: AppButtonVariant.primary,
          onPressed: () => Navigator.of(context).pop(false),
        ),
      ],
    ),
  );
  if (deleteData == null || !context.mounted) return;

  // 先回列表，等这一帧画完（路由记下了新地址）再卸：卸载会刷新路由，
  // 同一帧里做的话 go_router 会把详情页又推回来
  final navigator = Navigator.of(context);
  if (navigator.canPop()) {
    navigator.pop();
  } else {
    context.go('/settings/plugins');
  }
  await WidgetsBinding.instance.endOfFrame;
  try {
    await manager.uninstall(module.id, deleteData: deleteData);
    if (stable.mounted) {
      AppToast.show(
        stable,
        l10n.settings_pluginUninstalledToast(name),
        icon: AppIcons.trash,
      );
    }
  } on Object catch (e, s) {
    _log.severe('卸载插件 ${module.id} 失败', e, s);
    if (stable.mounted) await _showFailure(stable, l10n.settings_pluginOops);
  }
}

/// 问一句再删掉读不出来的插件
Future<void> removeBrokenPlugin(
  BuildContext context,
  WidgetRef ref,
  BrokenPlugin plugin,
) async {
  final l10n = context.l10n;
  final stable = _stable(context);
  final manager = ref.read(pluginManagerProvider);
  final ok = await showAppSheet<bool>(
    context,
    builder: (context) => AppSheetBody(
      title: l10n.settings_pluginRemoveTitle(plugin.folder),
      message: l10n.settings_pluginRemoveMessage,
      actions: [
        AppButton(
          label: l10n.common_cancel,
          onPressed: () => Navigator.of(context).pop(false),
        ),
        AppButton(
          label: l10n.settings_pluginRemove,
          variant: AppButtonVariant.destructive,
          onPressed: () => Navigator.of(context).pop(true),
        ),
      ],
    ),
  );
  if (ok != true) return;
  try {
    await manager.removeBroken(plugin.folder);
  } on Object catch (e, s) {
    _log.severe('删除插件 ${plugin.folder} 失败', e, s);
    if (stable.mounted) await _showFailure(stable, l10n.settings_pluginOops);
  }
}

/// 新建插件（开发模式，P4-5b）：填名字和 id → 选位置 → 从模板生成、装上、连接 → 告诉用户文件在哪
Future<void> createPlugin(BuildContext context, WidgetRef ref) async {
  final l10n = context.l10n;
  final stable = _stable(context);
  final manager = ref.read(pluginManagerProvider);
  final pick = ref.read(pickPluginFolderProvider);
  final registry = ref.read(moduleRegistryProvider);
  final draft = await showAppSheet<PluginDraft>(
    context,
    builder: (context) =>
        CreatePluginSheet(isTaken: (id) => registry.byId(id) != null),
  );
  if (draft == null) return;
  try {
    final parent = await pick(l10n.settings_pluginPickCreateFolder);
    if (parent == null) return;
    final path = await manager.create(
      parent: parent,
      id: draft.id,
      name: draft.name,
    );
    if (!stable.mounted) return;
    await showAppSheet<void>(
      stable,
      builder: (context) => AppSheetBody(
        title: l10n.settings_pluginCreatedTitle(draft.name),
        message: l10n.settings_pluginCreatedMessage(path),
        actions: [
          AppButton(
            label: l10n.settings_pluginCopyPath,
            icon: AppIcons.copy,
            onPressed: () {
              unawaited(Clipboard.setData(ClipboardData(text: path)));
              Navigator.of(context).pop();
              AppToast.show(stable, l10n.settings_pluginPathCopied);
            },
          ),
          AppButton(
            label: l10n.settings_pluginCreatedOk,
            variant: AppButtonVariant.primary,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  } on PluginImportException catch (e) {
    if (stable.mounted) {
      await _showFailure(
        stable,
        e.message,
        title: l10n.settings_pluginCreateFailed,
      );
    }
  } on Object catch (e, s) {
    _log.severe('新建插件失败', e, s);
    if (stable.mounted) {
      await _showFailure(
        stable,
        l10n.settings_pluginOops,
        title: l10n.settings_pluginCreateFailed,
      );
    }
  }
}
