import 'dart:async';

import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/empty_state.dart';
import 'package:mosaic/design/components/text_field.dart';
import 'package:mosaic/design/components/toast.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/vault_lock.dart';
import 'package:mosaic/modules/authenticator/ui/vault_actions.dart';

/// 「密码」每个页面外面的门（P6-9）：设了访问密码、锁着时只显示锁屏（[VaultLockView]）。
///
/// 页面本身留着、只是藏起来（不画、点不到、键盘进不去、读屏读不到），解锁后没存的编辑还在。
/// 锁上的那一刻，盖在这一页上面的弹窗、菜单、面板（生成器、导出……）都关掉，免得露在锁屏上面。
class VaultLockGate extends ConsumerStatefulWidget {
  const VaultLockGate({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<VaultLockGate> createState() => _VaultLockGateState();
}

class _VaultLockGateState extends ConsumerState<VaultLockGate> {
  /// 只管自己正显示着的那一页：别的模块的分支里、被盖住的下一层不动
  void _closePopups() {
    if (!mounted || !TickerMode.valuesOf(context).enabled) return;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return;
    Navigator.of(
      context,
      rootNavigator: true,
    ).popUntil((r) => r is! PopupRoute);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(vaultLockProvider.select((v) => v.value?.locked ?? false), (
      was,
      locked,
    ) {
      if (locked && was == false) _closePopups();
    });
    final lock = ref.watch(vaultLockProvider);
    final Widget? cover = switch (lock) {
      AsyncData(:final value) => value.locked ? const VaultLockView() : null,
      AsyncError() => const _LockProblem(),
      _ => const SizedBox.expand(), // 还在读：先什么都不显示
    };
    final hidden = cover != null;
    return Stack(
      fit: StackFit.expand,
      children: [
        Offstage(
          offstage: hidden,
          child: ExcludeFocus(
            excluding: hidden,
            child: TickerMode(enabled: !hidden, child: widget.child),
          ),
        ),
        ?cover,
      ],
    );
  }
}

/// 锁屏：输访问密码解锁；「忘记密码？」只能清空重来
class VaultLockView extends ConsumerStatefulWidget {
  const VaultLockView({super.key});

  @override
  ConsumerState<VaultLockView> createState() => _VaultLockViewState();
}

class _VaultLockViewState extends ConsumerState<VaultLockView> {
  final _password = TextEditingController();
  final _focus = FocusNode();
  bool _busy = false;
  bool _wrong = false;

  @override
  void dispose() {
    _password.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _unlock() async {
    if (_busy || _password.text.isEmpty) return;
    setState(() {
      _busy = true;
      _wrong = false;
    });
    final ok = await ref
        .read(vaultLockProvider.notifier)
        .unlock(_password.text);
    // 输对了：锁屏已经被拿掉了
    if (!mounted) return;
    setState(() {
      _busy = false;
      _wrong = !ok;
    });
    if (!ok) {
      _password.clear();
      _focus.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return _LockFrame(
      title: l10n.authenticator_lockedTitle,
      message: l10n.authenticator_lockedMessage,
      children: [
        AppTextField(
          controller: _password,
          focusNode: _focus,
          placeholder: l10n.authenticator_accessPassword,
          icon: AppIcons.lockSimple,
          obscureText: true,
          sensitive: true,
          autofocus: true,
          enabled: !_busy,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => unawaited(_unlock()),
        ),
        if (_wrong) ...[
          const SizedBox(height: AppSpacing.sm),
          AccessPasswordNote(l10n.authenticator_accessPasswordWrong),
        ],
        const SizedBox(height: AppSpacing.md),
        AppButton(
          label: _busy
              ? l10n.authenticator_checking
              : l10n.authenticator_unlock,
          variant: AppButtonVariant.primary,
          onPressed: _busy ? null : () => unawaited(_unlock()),
        ),
        const SizedBox(height: AppSpacing.xs),
        _ForgetButton(enabled: !_busy),
      ],
    );
  }
}

/// 读不出访问密码（系统安全存储出错、内容坏了）：重试，或者清空重来
class _LockProblem extends ConsumerWidget {
  const _LockProblem();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return _LockFrame(
      title: l10n.authenticator_lockReadFailedTitle,
      message: l10n.authenticator_lockReadFailedMessage,
      icon: AppIcons.shieldWarning,
      children: [
        AppButton(
          label: l10n.common_retry,
          icon: AppIcons.arrowClockwise,
          variant: AppButtonVariant.primary,
          onPressed: ref.read(vaultLockProvider.notifier).retry,
        ),
        const SizedBox(height: AppSpacing.xs),
        const _ForgetButton(enabled: true),
      ],
    );
  }
}

/// 「忘记密码？」：说清楚会删掉什么，确认了才清空
class _ForgetButton extends ConsumerWidget {
  const _ForgetButton({required this.enabled});

  final bool enabled;

  Future<void> _forget(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final lock = ref.read(vaultLockProvider.notifier);
    final toastAt = Navigator.of(context, rootNavigator: true).context;
    final ok = await confirmVaultAction(
      context,
      title: l10n.authenticator_forgetTitle,
      message: l10n.authenticator_forgetMessage,
      confirmLabel: l10n.authenticator_forgetConfirm,
      icon: AppIcons.trash,
    );
    if (!ok) return;
    try {
      await lock.forget();
    } on Exception {
      // VaultStore 记了日志；访问密码最后才删，出错时还锁着
      if (toastAt.mounted) {
        AppToast.show(
          toastAt,
          l10n.authenticator_forgetFailed,
          icon: AppIcons.warningCircle,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => AppButton(
    label: context.l10n.authenticator_forgotAccessPassword,
    variant: AppButtonVariant.plain,
    onPressed: enabled ? () => unawaited(_forget(context, ref)) : null,
  );
}

/// 锁屏的版式：居中、最宽和弹窗一样；手机上弹出键盘时能滚
class _LockFrame extends StatelessWidget {
  const _LockFrame({
    required this.title,
    required this.message,
    required this.children,
    this.icon = AppIcons.lockSimple,
  });

  final String title;
  final String message;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    // SafeArea：手机布局下避开底部的 Dock
    return SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppLayout.dialogMaxWidth,
                ),
                child: EmptyState(
                  icon: icon,
                  title: title,
                  message: message,
                  action: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: children,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 输密码时的说明、出错提示（小字；出错时红色、读屏会念）
class AccessPasswordNote extends StatelessWidget {
  const AccessPasswordNote(this.text, {super.key, this.error = true});

  final String text;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      liveRegion: error,
      child: Text(
        text,
        style: t.text.caption.copyWith(
          fontWeight: FontWeight.w400,
          color: error ? t.colors.dangerInk : t.colors.textSecondary,
        ),
      ),
    );
  }
}
