import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/controls.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/authenticator/domain/backup_reminder.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/backup_prefs.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/vault_controller.dart';
import 'package:mosaic/modules/authenticator/ui/vault_routes.dart';

/// 列表顶上的提醒：改动没存上（能重试）、打开的是上一版（知道了就收起）、该备份了
/// （去备份 / 「×」以后再说，`backup_reminder.dart`）。都没有时什么都不画。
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
              variant: AppButtonVariant.plain,
              onPressed: () => unawaited(controller.retrySave()),
            ),
          ),
        if (s.recovered)
          _Notice(
            message: l10n.authenticator_recoveredNotice,
            action: AppButton(
              label: l10n.authenticator_dismiss,
              variant: AppButtonVariant.plain,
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
            action: AppButton(
              label: l10n.authenticator_goBackup,
              variant: AppButtonVariant.plain,
              onPressed: () => unawaited(context.push(VaultRoutes.backup)),
            ),
            // 「以后再说」：7 天里不提醒
            onClose: () =>
                unawaited(ref.read(backupStatusProvider.notifier).snooze()),
            closeTooltip: l10n.authenticator_later,
          ),
      ],
    );
  }
}

/// 一条提醒：小小的一条（UI-7：以前是一大块卡片，手机上占了小半屏）。
/// 左边警告图标和一两句话，一个链接样式的按钮，能关掉的右边有「×」。
///
/// 地方够宽时排成一行；窄（手机、电脑两栏的左栏，看的是这块地方多宽）时按钮放到字下面，
/// 字能占满一行，不会被挤成很窄的一条
class _Notice extends StatelessWidget {
  const _Notice({
    required this.message,
    required this.action,
    this.onClose,
    this.closeTooltip,
  });

  final String message;
  final Widget action;

  /// 右边的「×」；null 就没有
  final VoidCallback? onClose;
  final String? closeTooltip;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = t.colors;
    final close = onClose;
    final icon = Icon(
      AppIcons.warningCircle,
      size: AppIconSizes.toolbar,
      color: c.warning,
    );
    final text = Text(message, style: t.text.callout);
    final closeButton = close == null
        ? null
        : AppIconButton(
            icon: AppIcons.x,
            tooltip: closeTooltip ?? context.l10n.common_close,
            onPressed: close,
          );
    // 链接样式的按钮自己左右有留白：字下面那个往左挪回去，和上面的字对齐
    final buttonPadding = ControlSizes.of(t.formFactor).buttonPadding;
    const gap = SizedBox(width: AppSpacing.sm);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: Semantics(
        liveRegion: true,
        child: AppSurface(
          radius: t.radii.lg,
          color: c.card,
          strokeColor: c.cardStroke,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              t.density.cardPadding,
              AppSpacing.sm,
              AppSpacing.sm,
              AppSpacing.sm,
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact =
                    constraints.maxWidth < AppLayout.compactContentWidth;
                if (!compact) {
                  return Row(
                    children: [
                      icon,
                      gap,
                      Expanded(child: text),
                      gap,
                      action,
                      ?closeButton,
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.sm),
                      child: icon,
                    ),
                    gap,
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.sm),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            text,
                            Transform.translate(
                              offset: Offset(-buttonPadding, 0),
                              child: action,
                            ),
                          ],
                        ),
                      ),
                    ),
                    ?closeButton,
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
