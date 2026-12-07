import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/sheet.dart';
import 'package:mosaic/design/components/sheet_body.dart';
import 'package:mosaic/design/components/toast.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/entry_clipboard.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/vault_controller.dart';

// 轻提示挂在最外层导航栈上：页面关掉了（删除后返回）提示也还在
BuildContext _stable(BuildContext context) =>
    Navigator.of(context, rootNavigator: true).context;

/// 复制条目里的一项（安全的剪贴板，[entryClipboardProvider]），提示「已复制 xx，30 秒后清空」。
/// [what] 是这一项的名字（「密码」「恢复码」）
Future<void> copyEntryText(
  BuildContext context,
  WidgetRef ref,
  String text,
  String what,
) => copyEntryTextWith(
  context,
  clearAfter: ref.read(copyClearAfterProvider),
  copy: ref.read(entryClipboardProvider),
  text: text,
  what: what,
);

/// 同 [copyEntryText]，给没有 WidgetRef 的地方（命令面板的命令，P6-8）用：
/// [clearAfter]、[copy] 从 [copyClearAfterProvider]、[entryClipboardProvider] 取
Future<void> copyEntryTextWith(
  BuildContext context, {
  required CopyClearAfter clearAfter,
  required Future<bool> Function(String text) copy,
  required String text,
  required String what,
}) async {
  final toastAt = _stable(context);
  final l10n = context.l10n;
  final message = switch (clearAfter) {
    CopyClearAfter.seconds30 => l10n.authenticator_copiedThenClear(
      what,
      l10n.authenticator_clear30s,
    ),
    CopyClearAfter.minute1 => l10n.authenticator_copiedThenClear(
      what,
      l10n.authenticator_clear1m,
    ),
    CopyClearAfter.never => l10n.authenticator_copied(what),
  };
  final failed = l10n.authenticator_copyFailed;
  final ok = await copy(text);
  if (toastAt.mounted) {
    AppToast.show(
      toastAt,
      ok ? message : failed,
      icon: ok ? AppIcons.copy : AppIcons.warningCircle,
    );
  }
}

/// 问一下再做（彻底删除、清空、重新开始）。点了确认返回 true
Future<bool> confirmVaultAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String? cancelLabel,
  IconData? icon,
}) async {
  final ok = await showAppSheet<bool>(
    context,
    builder: (context) => AppSheetBody(
      title: title,
      message: message,
      actions: [
        AppButton(
          label: cancelLabel ?? context.l10n.common_cancel,
          onPressed: () => Navigator.of(context).pop(false),
        ),
        AppButton(
          label: confirmLabel,
          icon: icon,
          variant: AppButtonVariant.destructive,
          onPressed: () => Navigator.of(context).pop(true),
        ),
      ],
    ),
  );
  return ok == true;
}

/// 移到「最近删除」（不用问：30 天内能恢复），提示一下。
/// [thenPop] 为 true 时先关掉当前页面（在条目页里删除）
Future<void> deleteEntry(
  BuildContext context,
  WidgetRef ref,
  String id, {
  bool thenPop = false,
}) async {
  // 页面关掉以后就不能再用 ref、context 了，先拿好
  final controller = ref.read(vaultControllerProvider.notifier);
  final toastAt = _stable(context);
  final message = context.l10n.authenticator_deleted;
  if (thenPop) Navigator.of(context).pop();
  await controller.delete(id);
  if (toastAt.mounted) {
    AppToast.show(toastAt, message, icon: AppIcons.trash);
  }
}

/// 有没改完的内容时问一下「放弃修改？」。可以走（没改过，或者选了放弃）返回 true
Future<bool> confirmDiscard(BuildContext context, {required bool dirty}) {
  if (!dirty) return Future.value(true);
  final l10n = context.l10n;
  return confirmVaultAction(
    context,
    title: l10n.authenticator_discardTitle,
    message: l10n.authenticator_discardMessage,
    confirmLabel: l10n.authenticator_discard,
    cancelLabel: l10n.authenticator_keepEditing,
  );
}

/// 设为常用 / 取消常用
void toggleFavorite(WidgetRef ref, String id) =>
    unawaited(ref.read(vaultControllerProvider.notifier).toggleFavorite(id));
