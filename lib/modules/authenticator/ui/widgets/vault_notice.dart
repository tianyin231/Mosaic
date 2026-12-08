import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/authenticator/domain/backup_reminder.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/backup_prefs.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/vault_controller.dart';
import 'package:mosaic/modules/authenticator/ui/vault_routes.dart';

/// 列表顶上的提醒：改动没存上（能重试）、打开的是上一版（知道了就收起）、该备份了
/// （去备份 / 以后再说，`backup_reminder.dart`）。都没有时什么都不画。
class VaultNotices extends ConsumerWidget {
  const VaultNotices({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final s = ref.watch(vaultControllerProvider).value;
    if (s == null || s.data == null) return const SizedBox.shrink();
    final controller = ref.read(vaultControllerProvider.notifier);
    final reminder = ref.watch(backupReminderProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (s.saveFailed)
          _Notice(
            message: l10n.authenticator_saveFailed,
            action: AppButton(
              label: l10n.common_retry,
              icon: AppIcons.arrowClockwise,
              onPressed: () => unawaited(controller.retrySave()),
            ),
          ),
        if (s.recovered)
          _Notice(
            message: l10n.authenticator_recoveredNotice,
            action: AppButton(
              label: l10n.authenticator_dismiss,
              onPressed: controller.dismissRecovered,
            ),
          ),
        if (reminder != null)
          _Notice(
            message: switch (reminder) {
              BackupReminder.never => l10n.authenticator_backupReminderNever,
              BackupReminder.stale => l10n.authenticator_backupReminderStale(
                backupStaleDays,
              ),
            },
            action: Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                AppButton(
                  label: l10n.authenticator_later,
                  onPressed: () => unawaited(
                    ref.read(backupStatusProvider.notifier).snooze(),
                  ),
                ),
                AppButton(
                  label: l10n.authenticator_goBackup,
                  icon: AppIcons.arrowsDownUp,
                  variant: AppButtonVariant.primary,
                  onPressed: () => unawaited(context.push(VaultRoutes.backup)),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.message, required this.action});

  final String message;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = t.colors;
    final icon = Icon(AppIcons.warningCircle, color: c.warning);
    const gap = SizedBox(width: AppSpacing.md);
    final text = Expanded(child: Text(message, style: t.text.callout));
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: Semantics(
        liveRegion: true,
        child: AppSurface(
          radius: t.radii.lg,
          color: c.card,
          strokeColor: c.cardStroke,
          child: Padding(
            padding: EdgeInsets.all(t.density.cardPadding),
            // 窄（手机、电脑两栏的左栏）：按钮放到文字下面，文字不会被挤成一条。
            // 看的是这块地方有多宽，不是窗口多宽
            child: LayoutBuilder(
              builder: (context, constraints) =>
                  constraints.maxWidth < AppLayout.compactContentWidth
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [icon, gap, text],
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Align(alignment: Alignment.centerRight, child: action),
                      ],
                    )
                  : Row(children: [icon, gap, text, gap, action]),
            ),
          ),
        ),
      ),
    );
  }
}
