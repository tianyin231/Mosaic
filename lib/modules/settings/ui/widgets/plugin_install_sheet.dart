import 'package:flutter/widgets.dart';

import 'package:mosaic/core/module/plugin_info.dart';
import 'package:mosaic/core/module/plugin_manager.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/sheet.dart';
import 'package:mosaic/design/components/sheet_body.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/settings/ui/plugin_texts.dart';

/// 装之前给用户看：是什么、谁写的、要什么权限。点了安装返回 true
Future<bool> confirmPluginInstall(
  BuildContext context,
  PluginCandidate candidate,
) async {
  final l10n = context.l10n;
  final (title, action) = switch (candidate.change) {
    PluginChange.install => (
      l10n.settings_pluginInstallTitle(candidate.name),
      l10n.settings_pluginInstall,
    ),
    PluginChange.update => (
      l10n.settings_pluginUpdateTitle(candidate.name),
      l10n.settings_pluginUpdate,
    ),
    PluginChange.reinstall => (
      l10n.settings_pluginReinstallTitle(candidate.name),
      l10n.settings_pluginReinstall,
    ),
    PluginChange.downgrade => (
      l10n.settings_pluginDowngradeTitle(candidate.name),
      l10n.settings_pluginDowngrade,
    ),
  };
  final ok = await showAppSheet<bool>(
    context,
    builder: (context) => AppSheetBody(
      title: title,
      message: candidate.description,
      scrollable: true,
      actions: [
        AppButton(
          label: context.l10n.common_cancel,
          onPressed: () => Navigator.of(context).pop(false),
        ),
        AppButton(
          label: action,
          variant: AppButtonVariant.primary,
          onPressed: () => Navigator.of(context).pop(true),
        ),
      ],
      child: _Details(candidate: candidate),
    ),
  );
  return ok ?? false;
}

class _Details extends StatelessWidget {
  const _Details({required this.candidate});

  final PluginCandidate candidate;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final l10n = context.l10n;
    final info = candidate.info;
    final installed = candidate.installed;
    final secondary = t.text.callout.copyWith(color: t.colors.textSecondary);
    final permissions = [
      for (final p in PluginPermission.values)
        if (info.permissions.contains(p)) p,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          installed == null || installed.version == info.version
              ? l10n.settings_version(info.version)
              : l10n.settings_pluginVersionChange(
                  installed.version,
                  info.version,
                ),
          style: secondary,
        ),
        if (info.author != null)
          Text(l10n.settings_pluginBy(info.author!), style: secondary),
        if (candidate.change == PluginChange.downgrade) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            l10n.settings_pluginDowngradeWarning,
            style: t.text.callout.copyWith(color: t.colors.dangerInk),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        Text(l10n.settings_pluginPermissions, style: t.text.headline),
        const SizedBox(height: AppSpacing.xs),
        if (permissions.isEmpty)
          Text(l10n.settings_pluginNoPermissions, style: secondary),
        for (final p in permissions) ...[
          _Permission(
            text: pluginPermissionText(context, p),
            // 第一次装时全是新的，不用特别标
            isNew: installed != null && candidate.newPermissions.contains(p),
          ),
          const SizedBox(height: AppSpacing.xs),
        ],
        const SizedBox(height: AppSpacing.sm),
        Text(
          l10n.settings_pluginTrustHint,
          style: t.text.caption.copyWith(
            fontWeight: FontWeight.w400,
            color: t.colors.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _Permission extends StatelessWidget {
  const _Permission({required this.text, required this.isNew});

  final PluginText text;
  final bool isNew;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isNew
              ? context.l10n.settings_pluginNewPermission(text.label)
              : text.label,
          style: t.text.callout.copyWith(
            fontWeight: FontWeight.w600,
            color: isNew ? t.colors.accentInk : t.colors.textPrimary,
          ),
        ),
        if (text.description != null)
          Text(
            text.description!,
            style: t.text.caption.copyWith(
              fontWeight: FontWeight.w400,
              color: t.colors.textSecondary,
            ),
          ),
      ],
    );
  }
}
