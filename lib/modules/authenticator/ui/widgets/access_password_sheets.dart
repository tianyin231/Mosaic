import 'dart:async';

import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/sheet.dart';
import 'package:mosaic/design/components/sheet_body.dart';
import 'package:mosaic/design/components/text_field.dart';
import 'package:mosaic/design/components/toast.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/vault_lock.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/vault_lock_gate.dart';

/// 设置访问密码（输两遍）。设好了提示一下
Future<void> showSetAccessPasswordSheet(BuildContext context) =>
    _show(context, _Mode.set);

/// 关闭访问密码（先输现在的）
Future<void> showTurnOffAccessPasswordSheet(BuildContext context) =>
    _show(context, _Mode.turnOff);

/// 修改访问密码（现在的 + 两遍新的）
Future<void> showChangeAccessPasswordSheet(BuildContext context) =>
    _show(context, _Mode.change);

enum _Mode { set, turnOff, change }

Future<void> _show(BuildContext context, _Mode mode) async {
  final l10n = context.l10n;
  final toastAt = Navigator.of(context, rootNavigator: true).context;
  final done = await showAppSheet<bool>(
    context,
    builder: (context) => _AccessPasswordSheet(mode: mode),
  );
  if (done != true || !toastAt.mounted) return;
  AppToast.show(toastAt, switch (mode) {
    _Mode.set => l10n.authenticator_accessPasswordSaved,
    _Mode.turnOff => l10n.authenticator_accessPasswordTurnedOff,
    _Mode.change => l10n.authenticator_accessPasswordChanged,
  }, icon: AppIcons.lockSimple);
}

class _AccessPasswordSheet extends ConsumerStatefulWidget {
  const _AccessPasswordSheet({required this.mode});

  final _Mode mode;

  @override
  ConsumerState<_AccessPasswordSheet> createState() =>
      _AccessPasswordSheetState();
}

class _AccessPasswordSheetState extends ConsumerState<_AccessPasswordSheet> {
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _again = TextEditingController();
  final _currentFocus = FocusNode();
  bool _busy = false;
  String? _error;

  bool get _needsCurrent => widget.mode != _Mode.set;
  bool get _needsNew => widget.mode != _Mode.turnOff;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _again.dispose();
    _currentFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final l10n = context.l10n;
    final lock = ref.read(vaultLockProvider.notifier);
    String? problem;
    if ((_needsCurrent && _current.text.isEmpty) ||
        (_needsNew && _new.text.isEmpty)) {
      problem = l10n.authenticator_accessPasswordEmpty;
    } else if (_needsNew && _new.text != _again.text) {
      problem = l10n.authenticator_accessPasswordMismatch;
    }
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_needsCurrent && !await lock.check(_current.text)) {
        if (!mounted) return;
        setState(() {
          _busy = false;
          _error = l10n.authenticator_accessPasswordWrong;
        });
        _current.clear();
        _currentFocus.requestFocus();
        return;
      }
      if (widget.mode == _Mode.turnOff) {
        await lock.turnOff();
      } else {
        await lock.setPassword(_new.text);
      }
    } on Exception {
      // 系统安全存储出错（KeyStore 记了种类，没有内容）
      if (mounted) {
        setState(() {
          _busy = false;
          _error = l10n.authenticator_accessPasswordSaveFailed;
        });
      }
      return;
    }
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final (title, message) = switch (widget.mode) {
      _Mode.set => (
        l10n.authenticator_setAccessPasswordTitle,
        l10n.authenticator_setAccessPasswordMessage,
      ),
      _Mode.turnOff => (
        l10n.authenticator_turnOffAccessPasswordTitle,
        l10n.authenticator_turnOffAccessPasswordMessage,
      ),
      _Mode.change => (
        l10n.authenticator_changeAccessPassword,
        l10n.authenticator_changeAccessPasswordMessage,
      ),
    };
    final confirm = switch (widget.mode) {
      _Mode.set => l10n.authenticator_setAccessPasswordTitle,
      _Mode.turnOff => l10n.authenticator_turnOff,
      _Mode.change => l10n.authenticator_changeAccessPassword,
    };
    final error = _error;
    AppTextField field(
      TextEditingController controller,
      String placeholder, {
      FocusNode? focusNode,
      bool autofocus = false,
      bool last = false,
    }) => AppTextField(
      controller: controller,
      focusNode: focusNode,
      placeholder: placeholder,
      icon: AppIcons.lockSimple,
      obscureText: true,
      sensitive: true,
      autofocus: autofocus,
      enabled: !_busy,
      textInputAction: last ? TextInputAction.done : TextInputAction.next,
      onSubmitted: last ? (_) => unawaited(_submit()) : null,
    );
    return AppSheetBody(
      title: title,
      message: message,
      scrollable: true,
      actions: [
        AppButton(
          label: l10n.common_cancel,
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
        ),
        AppButton(
          label: _busy ? l10n.authenticator_checking : confirm,
          variant: widget.mode == _Mode.turnOff
              ? AppButtonVariant.destructive
              : AppButtonVariant.primary,
          onPressed: _busy ? null : () => unawaited(_submit()),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_needsCurrent)
            field(
              _current,
              l10n.authenticator_currentAccessPassword,
              focusNode: _currentFocus,
              autofocus: true,
              last: !_needsNew,
            ),
          if (_needsCurrent && _needsNew) const SizedBox(height: AppSpacing.sm),
          if (_needsNew) ...[
            field(
              _new,
              l10n.authenticator_newAccessPassword,
              autofocus: !_needsCurrent,
            ),
            const SizedBox(height: AppSpacing.sm),
            field(_again, l10n.authenticator_accessPasswordAgain, last: true),
          ],
          if (error != null) ...[
            const SizedBox(height: AppSpacing.sm),
            AccessPasswordNote(error),
          ],
        ],
      ),
    );
  }
}
