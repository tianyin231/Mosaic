import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/sheet.dart';
import 'package:mosaic/design/components/sheet_body.dart';
import 'package:mosaic/design/components/text_field.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/authenticator/domain/entry_list.dart';
import 'package:mosaic/modules/authenticator/domain/quietkey.dart';
import 'package:mosaic/modules/authenticator/domain/vault_entry.dart';
import 'package:mosaic/modules/authenticator/domain/vault_import.dart';
import 'package:mosaic/modules/authenticator/ui/vault_texts.dart';

/// 备份密码最短几位（模块说明 5.3：备份文件被别人拿到时，全靠它别太简单）
const int minBackupPasswordLength = 8;

/// 弹出「导出加密备份」这类：密码输两遍 → [encrypt]（PBKDF2 一两秒）。返回文件内容，取消返回 null。
/// [count] 是要导出几条，0 时「导出」点不了
Future<Uint8List?> showEncryptExportSheet(
  BuildContext context, {
  required String title,
  required String message,
  required int count,
  required Future<List<int>> Function(String password) encrypt,
}) => showAppSheet<Uint8List>(
  context,
  builder: (context) => _ExportSheet(
    title: title,
    message: message,
    count: count,
    encrypt: encrypt,
  ),
);

/// 弹出「输入密码」：用 [open] 解开。密码不对时留在弹窗里重输。返回里面的条目，取消返回 null
Future<List<VaultEntry>?> showImportPasswordSheet(
  BuildContext context, {
  required String title,
  required String message,
  required Future<List<VaultEntry>> Function(String password) open,
}) => showAppSheet<List<VaultEntry>>(
  context,
  builder: (context) =>
      _PasswordSheet(title: title, message: message, open: open),
);

/// 弹出「粘贴要导入的文字」。返回粘贴的文字，取消返回 null
Future<String?> showPasteImportSheet(BuildContext context) =>
    showAppSheet<String>(context, builder: (context) => const _PasteSheet());

/// 弹出导入预览：新加几条（其中哪几条可能重复）、补上验证码几条、跳过几条。点「导入」返回 true。
/// [deleteFileHint]：选的是浏览器的明文 CSV，提醒导入后删掉它
Future<bool> showImportPreviewSheet(
  BuildContext context, {
  required ImportPlan plan,
  bool deleteFileHint = false,
}) async {
  final ok = await showAppSheet<bool>(
    context,
    builder: (context) =>
        _PreviewSheet(plan: plan, deleteFileHint: deleteFileHint),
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

class _ExportSheet extends StatefulWidget {
  const _ExportSheet({
    required this.title,
    required this.message,
    required this.count,
    required this.encrypt,
  });

  final String title;
  final String message;
  final int count;
  final Future<List<int>> Function(String password) encrypt;

  @override
  State<_ExportSheet> createState() => _ExportSheetState();
}

class _ExportSheetState extends State<_ExportSheet> {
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
    final bytes = await widget.encrypt(password);
    if (mounted) Navigator.of(context).pop(Uint8List.fromList(bytes));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final count = widget.count;
    return AppSheetBody(
      title: widget.title,
      message: widget.message,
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
  const _PasswordSheet({
    required this.title,
    required this.message,
    required this.open,
  });

  final String title;
  final String message;
  final Future<List<VaultEntry>> Function(String password) open;

  @override
  State<_PasswordSheet> createState() => _PasswordSheetState();
}

class _PasswordSheetState extends State<_PasswordSheet> {
  final _password = TextEditingController();
  bool _busy = false;
  ImportException? _problem;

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
      final entries = await widget.open(_password.text);
      if (mounted) Navigator.of(context).pop(entries);
    } on ImportException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _problem = e;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final problem = _problem;
    return AppSheetBody(
      title: widget.title,
      message: widget.message,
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
  const _PreviewSheet({required this.plan, required this.deleteFileHint});

  final ImportPlan plan;
  final bool deleteFileHint;

  /// 「可能重复」最多列出几条
  static const _maxListed = 5;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = context.tokens;
    final nothing = plan.changesNothing;
    final duplicates = plan.possibleDuplicates;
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
      scrollable: true,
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
                if (duplicates.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    l10n.authenticator_importDuplicates(duplicates.length),
                    style: t.text.body.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  for (final e in duplicates.take(_maxListed))
                    Text(
                      e.username.trim().isEmpty
                          ? entryDisplayTitle(e) ?? l10n.authenticator_untitled
                          : l10n.authenticator_importDuplicateItem(
                              entryDisplayTitle(e) ??
                                  l10n.authenticator_untitled,
                              e.username.trim(),
                            ),
                      style: t.text.callout,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  if (duplicates.length > _maxListed)
                    Text(
                      l10n.authenticator_importDuplicatesMore(
                        duplicates.length - _maxListed,
                      ),
                      style: t.text.callout.copyWith(
                        color: t.colors.textSecondary,
                      ),
                    ),
                  const SizedBox(height: AppSpacing.xs),
                  _Note(l10n.authenticator_importDuplicatesHint),
                ],
                if (deleteFileHint) ...[
                  const SizedBox(height: AppSpacing.md),
                  _Note(l10n.authenticator_importDeleteCsvHint),
                ],
              ],
            ),
    );
  }
}

class _PasteSheet extends StatefulWidget {
  const _PasteSheet();

  @override
  State<_PasteSheet> createState() => _PasteSheetState();
}

class _PasteSheetState extends State<_PasteSheet> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AppSheetBody(
      title: l10n.authenticator_pasteImport,
      message: l10n.authenticator_pasteImportMessage,
      scrollable: true,
      actions: [
        AppButton(
          label: l10n.common_cancel,
          onPressed: () => Navigator.of(context).pop(),
        ),
        ListenableBuilder(
          listenable: _text,
          builder: (context, _) => AppButton(
            label: l10n.authenticator_next,
            variant: AppButtonVariant.primary,
            onPressed: _text.text.trim().isEmpty
                ? null
                : () => Navigator.of(context).pop(_text.text),
          ),
        ),
      ],
      child: AppTextField(
        controller: _text,
        placeholder: l10n.authenticator_pastePlaceholder,
        maxLines: 8,
        sensitive: true,
        autofocus: true,
        keyboardType: TextInputType.multiline,
      ),
    );
  }
}

/// 导入不了的说明（[ImportException]）：哪一行、哪一个不对时带上第几行和原因
String importProblemMessage(BuildContext context, ImportException e) {
  final l10n = context.l10n;
  String reason() => switch ((e.lineProblem, e.otpProblem)) {
    (ImportLineProblem.csvColumns, _) => l10n.authenticator_importCsvColumns,
    (ImportLineProblem.csvQuote, _) => l10n.authenticator_importCsvQuote,
    (ImportLineProblem.notTotp, _) => l10n.authenticator_importNotTotp,
    (ImportLineProblem.notAccount, _) => l10n.authenticator_importNotAccount,
    (null, final p?) => otpProblemText(context, p),
    (null, null) => l10n.authenticator_importDamaged,
  };
  return switch (e.problem) {
    ImportProblem.badLine => l10n.authenticator_importBadLine(
      e.position ?? 0,
      reason(),
    ),
    ImportProblem.badAccount => l10n.authenticator_importBadAccount(
      e.position ?? 0,
      reason(),
    ),
    ImportProblem.empty => l10n.authenticator_importEmpty,
    ImportProblem.tooMany => l10n.authenticator_importTooMany(
      QuietKey.maxAccounts,
    ),
    ImportProblem.notRecognized => l10n.authenticator_importNotRecognized,
    ImportProblem.tooLarge => l10n.authenticator_importTooLarge,
    ImportProblem.unreadable => l10n.authenticator_importUnreadable,
    ImportProblem.damaged => l10n.authenticator_importDamaged,
    ImportProblem.unknownVersion ||
    ImportProblem.tooNew => l10n.authenticator_importTooNew,
    ImportProblem.wrongPassword => l10n.authenticator_importWrongPassword,
  };
}
