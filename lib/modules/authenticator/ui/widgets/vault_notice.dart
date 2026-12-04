import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/vault_controller.dart';

/// 列表顶上的提醒：改动没存上（能重试）、打开的是上一版（知道了就收起）。都没有时什么都不画。
class VaultNotices extends ConsumerWidget {
  const VaultNotices({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final s = ref.watch(vaultControllerProvider).value;
    if (s == null || s.data == null) return const SizedBox.shrink();
    final controller = ref.read(vaultControllerProvider.notifier);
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
            child: Row(
              children: [
                Icon(AppIcons.warningCircle, color: c.warning),
                const SizedBox(width: AppSpacing.md),
                Expanded(child: Text(message, style: t.text.callout)),
                const SizedBox(width: AppSpacing.md),
                action,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
