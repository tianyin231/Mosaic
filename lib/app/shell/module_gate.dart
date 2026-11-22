import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/core/module/module_providers.dart';
import 'package:mosaic/core/module/module_registry.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';

/// 模块页面的「门」：模块初始化好之前不显示它的页面（懒初始化，ARCHITECTURE.md 第 4 节）。
///
/// - 初始化中：先空着（一般很快，不值得闪一下加载动画）
/// - 失败：显示一句人话 + 「重试」按钮，详细错误在日志里
class ModuleGate extends ConsumerWidget {
  const ModuleGate({super.key, required this.moduleId, required this.child});

  final String moduleId;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ready = ref.watch(moduleReadyProvider(moduleId));
    return switch (ready) {
      AsyncData() => child,
      AsyncError() => _Failed(
        title: ref.read(moduleRegistryProvider).byId(moduleId)?.title(context),
        onRetry: () => ref.invalidate(moduleReadyProvider(moduleId)),
      ),
      _ => const SizedBox.expand(),
    };
  }
}

class _Failed extends StatelessWidget {
  const _Failed({required this.title, required this.onRetry});

  final String? title;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return SizedBox.expand(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                AppIcons.warningCircle,
                size: AppSpacing.xxl,
                color: t.colors.textSecondary,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                context.l10n.shell_moduleFailed(
                  title ?? context.l10n.shell_thisModule,
                ),
                style: t.text.headline,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                context.l10n.shell_moduleFailedMessage,
                textAlign: TextAlign.center,
                style: t.text.callout.copyWith(color: t.colors.textSecondary),
              ),
              const SizedBox(height: AppSpacing.lg),
              AppButton(
                label: context.l10n.common_retry,
                icon: AppIcons.arrowClockwise,
                variant: AppButtonVariant.primary,
                onPressed: onRetry,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
