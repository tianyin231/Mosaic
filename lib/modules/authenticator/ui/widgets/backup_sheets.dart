import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/services/secure/password_seal.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/sheet.dart';
import 'package:mosaic/design/components/sheet_body.dart';
import 'package:mosaic/design/components/text_field.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/authenticator/domain/mosaic_backup.dart';
import 'package:mosaic/modules/authenticator/domain/vault_data.dart';
import 'package:mosaic/modules/authenticator/domain/vault_entry.dart';
import 'package:mosaic/modules/authenticator/domain/vault_import.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/backup_prefs.dart';

/// 备份密码最短几位（模块说明 5.3：备份文件被别人拿到时，全靠它别太简单）
const int minBackupPasswordLength = 8;

/// 弹出「导出加密备份」：备份密码输两遍 → 加密（一两秒）。返回文件内容，取消返回 null
Future<Uint8List?> showExportBackupSheet(
  BuildContext context, {
  required VaultData data,
}) => showAppSheet<Uint8List>(
  context,
  builder: (context) => _ExportSheet(data: data),
);

/// 弹出「输入备份密码」：解开 [sealed]。密码不对时留在弹窗里重输。返回里面的条目，取消返回 null
Future<List<VaultEntry>?> showBackupPasswordSheet(
  BuildContext context, {
  required PasswordSealed sealed,
  required String fileName,
}) => showAppSheet<List<VaultEntry>>(
  context,
  builder: (context) => _PasswordSheet(sealed: sealed, fileName: fileName),
);

/// 弹出导入预览：新加几条、补上验证码几条、跳过几条。点「导入」返回 true
Future<bool> showImportPreviewSheet(
  BuildContext context, {
  required ImportPlan plan,
}) async {
  final ok = await showAppSheet<bool>(
    context,
    builder: (context) => _PreviewSheet(plan: plan),
  );
  return ok == true;
}

/// 弹窗里的说明、出错的提示
class _Note extends StatelessWidget {
  const _Note(this.text, {this.error = false});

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

class _ExportSheet extends ConsumerStatefulWidget {
  const _ExportSheet({required this.data});

  final VaultData data;

  @override
  ConsumerState<_ExportSheet> createState() => _ExportSheetState();
}

class _ExportSheetState extends ConsumerState<_ExportSheet> {
  final _password = TextEditingController();
  final _again = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _export() async {
    final l10n = context.l10n;
    final password = _password.text;
    if (password.length < minBackupPasswordLength) {
      setState(
        () => _error = l10n.authenticator_backupPasswordTooShort(
          minBackupPasswordLength,
        ),
      );
      return;
    }
    if (password != _again.text) {
      setState(() => _error = l10n.authenticator_backupPasswordMismatch);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final bytes = await MosaicBackup.export(
      widget.data,
      password,
      iterations: ref.read(backupIterationsProvider),
    );
    if (mounted) Navigator.of(context).pop(Uint8List.fromList(bytes));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final count = widget.data.active.length;
    return AppSheetBody(
      title: l10n.authenticator_exportBackup,
      message: l10n.authenticator_exportBackupMessage(count),
      scrollable: true,
      actions: [
        AppButton(
          label: l10n.common_cancel,
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
        ),
        AppButton(
          label: _busy
              ? l10n.authenticator_encrypting
              : l10n.authenticator_exportAction,
          icon: AppIcons.downloadSimple,
          variant: AppButtonVariant.primary,
          onPressed: _busy || count == 0 ? null : () => unawaited(_export()),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(
            controller: _password,
            placeholder: l10n.authenticator_backupPassword,
            icon: AppIcons.lockSimple,
            obscureText: true,
            sensitive: true,
            autofocus: true,
            enabled: !_busy,
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: AppSpacing.sm),
          AppTextField(
            controller: _again,
            placeholder: l10n.authenticator_backupPasswordAgain,
            icon: AppIcons.lockSimple,
            obscureText: true,
            sensitive: true,
            enabled: !_busy,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => unawaited(_export()),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (_error != null)
            _Note(_error!, error: true)
          else
            _Note(l10n.authenticator_backupPasswordWarning),
        ],
      ),
    );
  }
}

class _PasswordSheet extends StatefulWidget {
  const _PasswordSheet({required this.sealed, required this.fileName});

  final PasswordSealed sealed;
  final String fileName;

  @override
  State<_PasswordSheet> createState() => _PasswordSheetState();
}

class _PasswordSheetState extends State<_PasswordSheet> {
  final _password = TextEditingController();
  bool _busy = false;
  ImportProblem? _problem;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    if (_password.text.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      final entries = await MosaicBackup.open(widget.sealed, _password.text);
      if (mounted) Navigator.of(context).pop(entries);
    } on ImportException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _problem = e.problem;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final problem = _problem;
    return AppSheetBody(
      title: l10n.authenticator_enterBackupPassword,
      message: l10n.authenticator_enterBackupPasswordMessage(widget.fileName),
      scrollable: true,
      actions: [
        AppButton(
          label: l10n.common_cancel,
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
        ),
        AppButton(
          label: _busy
              ? l10n.authenticator_decrypting
              : l10n.authenticator_openBackup,
          variant: AppButtonVariant.primary,
          onPressed: _busy ? null : () => unawaited(_open()),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(
            controller: _password,
            placeholder: l10n.authenticator_backupPassword,
            icon: AppIcons.lockSimple,
            obscureText: true,
            sensitive: true,
            autofocus: true,
            enabled: !_busy,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => unawaited(_open()),
          ),
          if (problem != null) ...[
            const SizedBox(height: AppSpacing.sm),
            _Note(importProblemMessage(context, problem), error: true),
          ],
        ],
      ),
    );
  }
}

class _PreviewSheet extends StatelessWidget {
  const _PreviewSheet({required this.plan});

  final ImportPlan plan;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = context.tokens;
    final nothing = plan.changesNothing;
    final lines = [
      if (plan.added.isNotEmpty)
        l10n.authenticator_importAdds(plan.added.length),
      if (plan.otpFills.isNotEmpty)
        l10n.authenticator_importFills(plan.otpFills.length),
      if (plan.skipped.isNotEmpty)
        l10n.authenticator_importSkips(plan.skipped.length),
    ];
    return AppSheetBody(
      title: l10n.authenticator_importPreview,
      message: nothing ? l10n.authenticator_importNothing : null,
      actions: nothing
          ? [
              AppButton(
                label: l10n.authenticator_dismiss,
                variant: AppButtonVariant.primary,
                onPressed: () => Navigator.of(context).pop(false),
              ),
            ]
          : [
              AppButton(
                label: l10n.common_cancel,
                onPressed: () => Navigator.of(context).pop(false),
              ),
              AppButton(
                label: l10n.authenticator_importAction,
                icon: AppIcons.uploadSimple,
                variant: AppButtonVariant.primary,
                onPressed: () => Navigator.of(context).pop(true),
              ),
            ],
      child: nothing
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final line in lines)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                    child: Text(line, style: t.text.body),
                  ),
                if (plan.skipped.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xs),
                  _Note(l10n.authenticator_importSkipsHint),
                ],
              ],
            ),
    );
  }
}

/// 导入不了的说明（[ImportProblem]）
String importProblemMessage(BuildContext context, ImportProblem problem) {
  final l10n = context.l10n;
  return switch (problem) {
    ImportProblem.notRecognized => l10n.authenticator_importNotRecognized,
    ImportProblem.tooLarge => l10n.authenticator_importTooLarge,
    ImportProblem.unreadable => l10n.authenticator_importUnreadable,
    ImportProblem.damaged => l10n.authenticator_importDamaged,
    ImportProblem.unknownVersion ||
    ImportProblem.tooNew => l10n.authenticator_importTooNew,
    ImportProblem.wrongPassword => l10n.authenticator_importWrongPassword,
  };
}
