import 'package:flutter/widgets.dart';

import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/l10n/l10n.dart';

/// 一行说明：名字 + 可选的一句解释
typedef PluginText = ({String label, String? description});

/// 插件的种类
PluginText pluginKindText(BuildContext context, PluginKind kind) {
  final l10n = context.l10n;
  return switch (kind) {
    PluginKind.native => (
      label: l10n.settings_pluginKindNative,
      description: l10n.settings_pluginKindNativeDescription,
    ),
    PluginKind.script => (
      label: l10n.settings_pluginKindScript,
      description: l10n.settings_pluginKindScriptDescription,
    ),
  };
}

/// 一项权限
PluginText pluginPermissionText(
  BuildContext context,
  PluginPermission permission,
) {
  final l10n = context.l10n;
  return switch (permission) {
    PluginPermission.storage => (
      label: l10n.settings_permissionStorage,
      description: l10n.settings_permissionStorageDescription,
    ),
    PluginPermission.network => (
      label: l10n.settings_permissionNetwork,
      description: l10n.settings_permissionNetworkDescription,
    ),
    PluginPermission.timer => (
      label: l10n.settings_permissionTimer,
      description: l10n.settings_permissionTimerDescription,
    ),
    PluginPermission.clipboardWrite => (
      label: l10n.settings_permissionClipboardWrite,
      description: l10n.settings_permissionClipboardWriteDescription,
    ),
    PluginPermission.pickFile => (
      label: l10n.settings_permissionPickFile,
      description: l10n.settings_permissionPickFileDescription,
    ),
    PluginPermission.notification => (
      label: l10n.settings_permissionNotification,
      description: l10n.settings_permissionNotificationDescription,
    ),
    PluginPermission.audio => (
      label: l10n.settings_permissionAudio,
      description: l10n.settings_permissionAudioDescription,
    ),
  };
}

/// 插件提供的功能，一项一行
List<PluginText> pluginFeatureTexts(BuildContext context, PluginFeatures f) {
  final l10n = context.l10n;
  return [
    if (f.page)
      (
        label: l10n.settings_featurePage,
        description: l10n.settings_featurePageDescription,
      ),
    if (f.homeWidgets.isNotEmpty)
      (
        label: l10n.settings_featureHomeWidgets,
        description: f.homeWidgets.join(' · '),
      ),
    if (f.commands.isNotEmpty)
      (
        label: l10n.settings_featureCommands,
        description: f.commands.join(' · '),
      ),
    if (f.search)
      (
        label: l10n.settings_featureSearch,
        description: l10n.settings_featureSearchDescription,
      ),
    if (f.fileTypes.isNotEmpty)
      (
        label: l10n.settings_featureFileTypes,
        // 什么都能打开时，再列具体的扩展名没有意义
        description: f.fileTypes.first == '*'
            ? l10n.settings_featureAnyFile
            : f.fileTypes.join(' · '),
      ),
    if (f.settings)
      (
        label: l10n.settings_featureSettings,
        description: l10n.settings_featureSettingsDescription,
      ),
    if (f.shellAccessory)
      (
        label: l10n.settings_featureAccessory,
        description: l10n.settings_featureAccessoryDescription,
      ),
  ];
}
