import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show SelectionArea;

import 'package:mosaic/core/module/module_registry.dart';
import 'package:mosaic/core/module/plugin_logs.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/empty_state.dart';
import 'package:mosaic/design/components/settings_rows.dart';
import 'package:mosaic/design/components/toast.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/design/tokens/typography.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/settings/ui/widgets/settings_sub_page.dart';

/// 一个脚本插件的调试日志（P4-5a）：`console.log`、出过的错、被停下。新的在上面。
///
/// 可以选中复制，也可以「复制全部」贴给别人（或 AI）看。只读 [PluginLogBook]，不会初始化插件
class PluginLogsPage extends ConsumerWidget {
  const PluginLogsPage({super.key, required this.pluginId});

  final String pluginId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final book = ref.watch(pluginLogBookProvider);
    final module = ref.watch(moduleRegistryProvider).byId(pluginId);
    return ListenableBuilder(
      listenable: book,
      builder: (context, _) {
        final entries = book.entries(pluginId);
        return SettingsSubPage(
          title: l10n.settings_pluginLogs,
          subtitle: module?.title(context) ?? pluginId,
          actions: [
            AppButton(
              label: l10n.settings_pluginLogsCopy,
              icon: AppIcons.copy,
              onPressed: entries.isEmpty
                  ? null
                  : () {
                      unawaited(
                        Clipboard.setData(
                          ClipboardData(text: formatPluginLogs(entries)),
                        ),
                      );
                      AppToast.show(context, l10n.settings_pluginLogsCopied);
                    },
            ),
            AppButton(
              label: l10n.settings_pluginLogsClear,
              icon: AppIcons.trash,
              onPressed: entries.isEmpty ? null : () => book.clear(pluginId),
            ),
          ],
          children: [
            if (entries.isEmpty)
              EmptyState(
                icon: AppIcons.info,
                title: l10n.settings_pluginLogsEmpty,
                message: l10n.settings_pluginLogsEmptyMessage,
              )
            else
              SelectionArea(
                child: SettingsGroup(
                  children: [
                    for (final e in entries.reversed) _LogRow(entry: e),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _LogRow extends StatelessWidget {
  const _LogRow({required this.entry});

  final PluginLogEntry entry;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final l10n = context.l10n;
    final (icon, color, label) = switch (entry.level) {
      PluginLogLevel.info => (
        AppIcons.info,
        t.colors.textTertiary,
        l10n.settings_pluginLogLevelInfo,
      ),
      PluginLogLevel.warning => (
        AppIcons.warning,
        t.colors.warning,
        l10n.settings_pluginLogLevelWarning,
      ),
      PluginLogLevel.error => (
        AppIcons.warningCircle,
        t.colors.dangerInk,
        l10n.settings_pluginLogLevelError,
      ),
    };
    final pad = SettingsRow.paddingOf(context);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: pad, vertical: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            label: label,
            child: Icon(icon, size: AppIconSizes.list, color: color),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  formatPluginLogTime(entry.time),
                  style: t.text.caption.copyWith(
                    fontWeight: FontWeight.w400,
                    color: t.colors.textTertiary,
                    fontFeatures: AppTypography.tabularFigures,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  entry.message,
                  style: AppTypography.mono(t.text.callout).copyWith(
                    color: entry.level == PluginLogLevel.error
                        ? t.colors.dangerInk
                        : t.colors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
