import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/empty_state.dart';
import 'package:mosaic/design/components/list_tile.dart';
import 'package:mosaic/design/components/page_header.dart';
import 'package:mosaic/design/components/toast.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/authenticator/domain/entry_list.dart';
import 'package:mosaic/modules/authenticator/domain/vault_entry.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/vault_controller.dart';
import 'package:mosaic/modules/authenticator/ui/vault_actions.dart';
import 'package:mosaic/modules/authenticator/ui/vault_texts.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/entry_avatar.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/page_frame.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/vault_problem_view.dart';

/// 最近删除（`/authenticator/trash`）：删除的条目放 30 天，能恢复、彻底删除、全部清空。
/// 最近删的在上面。
class TrashPage extends ConsumerWidget {
  const TrashPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final vault = ref.watch(vaultControllerProvider);
    final value = vault.value;
    if (vault is AsyncError || (value != null && value.data == null)) {
      return SafeArea(child: VaultProblemView(problem: value?.problem));
    }
    if (value == null) return const SizedBox.expand();
    final now = ref.read(authenticatorClockProvider)();
    final trash = value.data!.trash.toList()
      ..sort((a, b) => b.deletedAt!.compareTo(a.deletedAt!));

    return VaultPageFrame(
      header: AppPageHeader(
        title: l10n.authenticator_trash,
        subtitle: l10n.authenticator_trashHint,
        actions: [
          if (trash.isNotEmpty)
            AppButton(
              label: l10n.authenticator_emptyTrash,
              icon: AppIcons.trash,
              variant: AppButtonVariant.destructive,
              onPressed: () => unawaited(_emptyAll(context, ref, trash.length)),
            ),
        ],
      ),
      children: [
        if (trash.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xxl),
            child: EmptyState(
              icon: AppIcons.trash,
              title: l10n.authenticator_trashEmpty,
            ),
          )
        else
          for (final e in trash) _TrashRow(entry: e, now: now),
      ],
    );
  }

  Future<void> _emptyAll(BuildContext context, WidgetRef ref, int n) async {
    final l10n = context.l10n;
    final controller = ref.read(vaultControllerProvider.notifier);
    final ok = await confirmVaultAction(
      context,
      title: l10n.authenticator_emptyTrashTitle(n),
      message: l10n.authenticator_purgeMessage,
      confirmLabel: l10n.authenticator_purge,
      icon: AppIcons.trash,
    );
    if (ok) await controller.emptyTrash();
  }
}

class _TrashRow extends ConsumerWidget {
  const _TrashRow({required this.entry, required this.now});

  final VaultEntry entry;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final e = entry;
    final gone = e.deletedAt!.add(const Duration(days: trashKeepDays));
    // 不足一天的算一天（「0 天后」不好懂）
    final hours = gone.difference(now).inHours;
    final days = ((hours + 23) ~/ 24).clamp(1, trashKeepDays);
    return AppListTile(
      leading: EntryAvatar(title: entryDisplayTitle(e)),
      title: entryTitle(context, e),
      subtitle: l10n.authenticator_trashDaysLeft(days),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppButton(
            label: l10n.authenticator_restore,
            icon: AppIcons.arrowCounterClockwise,
            onPressed: () => unawaited(_restore(context, ref)),
          ),
          const SizedBox(width: AppSpacing.sm),
          AppIconButton(
            icon: AppIcons.x,
            tooltip: l10n.authenticator_purge,
            onPressed: () => unawaited(_purge(context, ref)),
          ),
        ],
      ),
    );
  }

  Future<void> _restore(BuildContext context, WidgetRef ref) async {
    final message = context.l10n.authenticator_restored;
    final toastAt = Navigator.of(context, rootNavigator: true).context;
    await ref.read(vaultControllerProvider.notifier).restore(entry.id);
    if (toastAt.mounted) {
      AppToast.show(toastAt, message, icon: AppIcons.arrowCounterClockwise);
    }
  }

  Future<void> _purge(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final controller = ref.read(vaultControllerProvider.notifier);
    final ok = await confirmVaultAction(
      context,
      title: l10n.authenticator_purgeTitle(entryTitle(context, entry)),
      message: l10n.authenticator_purgeMessage,
      confirmLabel: l10n.authenticator_purge,
      icon: AppIcons.trash,
    );
    if (ok) await controller.purge(entry.id);
  }
}
