import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/empty_state.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/authenticator/data/vault_store.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/vault_controller.dart';
import 'package:mosaic/modules/authenticator/ui/vault_actions.dart';
import 'package:mosaic/modules/authenticator/ui/vault_texts.dart';

/// 保险库打不开时的整页说明（[VaultProblem]）：出了什么事、能做什么。
///
/// 都能「重试」；钥匙没了、解不开、内容不对时还能「重新开始」（旧文件改名留着，先问一下）。
/// 系统存储出错、更新版本存的，不给「重新开始」：过一会儿、更新 App 就好了，不该让用户丢数据。
/// [problem] 为 null 表示意外出错（详细情况在日志里）。
class VaultProblemView extends ConsumerWidget {
  const VaultProblemView({super.key, required this.problem});

  final VaultProblem? problem;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final p = problem;
    final texts = p == null
        ? (
            title: l10n.authenticator_problemUnreadableTitle,
            message: l10n.authenticator_loadFailed,
          )
        : vaultProblemTexts(context, p);
    final canStartOver =
        p == VaultProblem.keyMissing ||
        p == VaultProblem.unreadable ||
        p == VaultProblem.damaged;
    final controller = ref.read(vaultControllerProvider.notifier);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppLayout.dialogMaxWidth),
        child: EmptyState(
          icon: AppIcons.shieldWarning,
          title: texts.title,
          message: texts.message,
          action: Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            alignment: WrapAlignment.center,
            children: [
              AppButton(
                label: l10n.common_retry,
                icon: AppIcons.arrowClockwise,
                variant: canStartOver
                    ? AppButtonVariant.secondary
                    : AppButtonVariant.primary,
                onPressed: controller.retryLoad,
              ),
              if (canStartOver)
                AppButton(
                  label: l10n.authenticator_startOver,
                  variant: AppButtonVariant.destructive,
                  onPressed: () => unawaited(_startOver(context, ref)),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _startOver(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final ok = await confirmVaultAction(
      context,
      title: l10n.authenticator_startOverTitle,
      message: l10n.authenticator_startOverMessage,
      confirmLabel: l10n.authenticator_startOver,
    );
    if (!ok) return;
    await ref.read(vaultControllerProvider.notifier).startOver();
  }
}
