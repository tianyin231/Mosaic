import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rfw/rfw.dart';

import 'package:mosaic/app/plugins/installed_plugins.dart';
import 'package:mosaic/app/plugins/plugin_instance.dart';
import 'package:mosaic/app/plugins/plugin_module.dart';
import 'package:mosaic/app/plugins/plugin_ui.dart';
import 'package:mosaic/core/module/module_providers.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';

/// 画插件 `ui.rfwtxt` 里的一个组件（`Page` 或 `HomeWidget`）。
/// 插件出错、停下来时，在下面说明，停下来的可以重新启动；可以打开调试日志（设置模块的页面）
class PluginView extends ConsumerWidget {
  const PluginView({
    super.key,
    required this.module,
    required this.widget,
    this.page = false,
  });

  final PluginModule module;
  final String widget;

  /// 页面：占满；首页小组件：按内容高度
  final bool page;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 页面在 ModuleGate 后面，小组件 needsInit，一般到这里时已经好了；被关掉、重启的一瞬间没有实例
    ref.watch(moduleIsReadyProvider(module.id));
    final instance = module.instance;
    if (instance == null) return const SizedBox.shrink();
    return ValueListenableBuilder<PluginStatus>(
      valueListenable: instance.status,
      builder: (context, status, _) {
        final view = !instance.hasUi
            ? const SizedBox.shrink()
            : RemoteWidget(
                key: ObjectKey(instance),
                runtime: instance.rfw,
                data: instance.content,
                widget: FullyQualifiedWidgetName(
                  PluginLibraries.plugin,
                  widget,
                ),
                onEvent: instance.dispatch,
              );
        final trouble = status.stopped != null || status.problems.isNotEmpty;
        if (page) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: view),
              if (trouble)
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: EdgeInsets.all(
                      AppLayout.pageInset(context.tokens.formFactor),
                    ),
                    child: _Trouble(
                      status: status,
                      onRestart: _restart(ref),
                      onLogs: () => _openLogs(context),
                    ),
                  ),
                ),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            view,
            if (trouble) ...[
              const SizedBox(height: AppSpacing.sm),
              _Trouble(
                status: status,
                onRestart: _restart(ref),
                onLogs: () => _openLogs(context),
              ),
            ],
          ],
        );
      },
    );
  }

  VoidCallback _restart(WidgetRef ref) =>
      () => unawaited(ref.read(pluginInstallerProvider).restart(module.id));

  /// 调试日志在设置里（插件管理 → 这个插件 → 调试日志）
  void _openLogs(BuildContext context) =>
      context.go('/settings/plugins/${module.id}/logs');
}

/// 出错的说明：停下来的原因（或者「插件出错了」）+ 最近几条错误 + 「重新启动」
class _Trouble extends StatelessWidget {
  const _Trouble({
    required this.status,
    required this.onRestart,
    required this.onLogs,
  });

  final PluginStatus status;
  final VoidCallback onRestart;
  final VoidCallback onLogs;

  static const int _shown = 3;
  static const int _maxLines = 8;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final l10n = context.l10n;
    final recent = status.problems.reversed.take(_shown).toList();
    return Semantics(
      container: true,
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(
                AppIcons.warningCircle,
                size: AppIconSizes.list,
                color: t.colors.dangerInk,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  status.stopped ?? l10n.shell_pluginProblems,
                  style: t.text.callout.copyWith(
                    fontWeight: FontWeight.w600,
                    color: t.colors.dangerInk,
                  ),
                ),
              ),
              AppButton(
                label: l10n.shell_pluginViewLogs,
                variant: AppButtonVariant.plain,
                onPressed: onLogs,
              ),
              if (status.stopped != null) ...[
                const SizedBox(width: AppSpacing.xs),
                AppButton(
                  label: l10n.shell_pluginRestart,
                  icon: AppIcons.arrowClockwise,
                  onPressed: onRestart,
                ),
              ],
            ],
          ),
          if (recent.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              recent.join('\n'),
              maxLines: _maxLines,
              overflow: TextOverflow.ellipsis,
              style: t.text.caption.copyWith(
                fontWeight: FontWeight.w400,
                color: t.colors.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
