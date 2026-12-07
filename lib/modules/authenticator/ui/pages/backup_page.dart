import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/module/module_providers.dart';
import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/page_header.dart';
import 'package:mosaic/design/components/settings_rows.dart';
import 'package:mosaic/design/components/sheet.dart';
import 'package:mosaic/design/components/sheet_body.dart';
import 'package:mosaic/design/components/toast.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/authenticator/data/backup_files.dart';
import 'package:mosaic/modules/authenticator/data/vault_store_owner.dart';
import 'package:mosaic/modules/authenticator/domain/import_formats.dart';
import 'package:mosaic/modules/authenticator/domain/mosaic_backup.dart';
import 'package:mosaic/modules/authenticator/domain/quietkey.dart';
import 'package:mosaic/modules/authenticator/domain/vault_data.dart';
import 'package:mosaic/modules/authenticator/domain/vault_import.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/backup_prefs.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/vault_controller.dart';
import 'package:mosaic/modules/authenticator/ui/vault_actions.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/backup_sheets.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/page_frame.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/vault_problem_view.dart';

/// 导入导出（`/authenticator/backup`，模块说明第 3 节）：上次备份是哪天、导出 Mosaic 加密备份；
/// 从文件或粘贴的文字导入（Mosaic 加密备份、栖钥的五种格式，`domain/import_formats.dart`）；
/// 浏览器的密码 CSV（Chrome、Edge、Firefox，P6-6c）；导出给栖钥（加密备份、验证链接）。
class BackupPage extends ConsumerWidget {
  const BackupPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final vault = ref.watch(vaultControllerProvider);
    final value = vault.value;
    if (vault is AsyncError || (value != null && value.data == null)) {
      return SafeArea(child: VaultProblemView(problem: value?.problem));
    }
    if (value == null) return const SizedBox.expand();
    final data = value.data!;
    final last = ref.watch(backupStatusProvider).lastBackupAt;
    final now = ref.read(authenticatorClockProvider)();
    final stacked = context.tokens.formFactor == FormFactor.mobile;
    // 栖钥、验证链接只带有验证码的
    final withOtp = data.active.where((e) => e.otp != null).length;

    return VaultPageFrame(
      header: AppPageHeader(
        title: l10n.authenticator_backup,
        subtitle: l10n.authenticator_backupSubtitle,
      ),
      children: [
        SettingsGroup(
          title: l10n.authenticator_backupGroup,
          children: [
            SettingsRow(
              label: l10n.authenticator_lastBackup,
              trailing: Text(
                last == null
                    ? l10n.authenticator_lastBackupNever
                    : _lastBackupText(context, last, now),
                style: context.tokens.text.callout.copyWith(
                  color: context.tokens.colors.textSecondary,
                ),
              ),
            ),
            SettingsRow(
              label: l10n.authenticator_exportBackup,
              description: l10n.authenticator_exportBackupHint,
              stacked: stacked,
              trailing: AppButton(
                label: l10n.authenticator_exportEllipsis,
                icon: AppIcons.downloadSimple,
                onPressed: data.active.isEmpty
                    ? null
                    : () => unawaited(_export(context, ref, data)),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),
        SettingsGroup(
          title: l10n.authenticator_importGroup,
          children: [
            SettingsRow(
              label: l10n.authenticator_importFile,
              description: l10n.authenticator_importFileHint,
              stacked: stacked,
              trailing: AppButton(
                label: l10n.authenticator_chooseFile,
                icon: AppIcons.uploadSimple,
                onPressed: () => unawaited(_importFile(context, ref)),
              ),
            ),
            SettingsRow(
              label: l10n.authenticator_pasteImport,
              description: l10n.authenticator_pasteImportHint,
              stacked: stacked,
              trailing: AppButton(
                label: l10n.authenticator_pasteEllipsis,
                icon: AppIcons.clipboardText,
                onPressed: () => unawaited(_importPasted(context, ref)),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),
        SettingsGroup(
          title: l10n.authenticator_exportOtpGroup,
          children: [
            SettingsRow(
              label: l10n.authenticator_exportQuietKey,
              description: l10n.authenticator_exportQuietKeyHint(withOtp),
              stacked: stacked,
              trailing: AppButton(
                label: l10n.authenticator_exportEllipsis,
                icon: AppIcons.downloadSimple,
                onPressed: withOtp == 0
                    ? null
                    : () => unawaited(_exportQuietKey(context, ref, data)),
              ),
            ),
            SettingsRow(
              label: l10n.authenticator_exportUris,
              description: l10n.authenticator_exportUrisHint(withOtp),
              stacked: stacked,
              trailing: AppButton(
                label: l10n.authenticator_exportEllipsis,
                icon: AppIcons.downloadSimple,
                onPressed: withOtp == 0
                    ? null
                    : () => unawaited(_exportUris(context, ref, data)),
              ),
            ),
          ],
        ),
      ],
    );
  }

  static String _lastBackupText(
    BuildContext context,
    DateTime last,
    DateTime now,
  ) {
    final l10n = context.l10n;
    final local = last.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    final date = '${local.year}-${two(local.month)}-${two(local.day)}';
    final days = now.difference(last).inDays;
    return days < 1
        ? l10n.authenticator_lastBackupToday(date)
        : l10n.authenticator_lastBackupDaysAgo(date, days);
  }

  /// 另存为。存好了返回 true；取消返回 false；出错提示一下、返回 false
  Future<bool> _save(
    BuildContext context,
    WidgetRef ref, {
    required String title,
    required String fileName,
    required List<int> bytes,
    String mimeType = 'application/json',
  }) async {
    final l10n = context.l10n;
    final files = ref.read(backupFilesProvider);
    final log = ref.read(moduleContextProvider(authenticatorModuleId)).log;
    final toastAt = Navigator.of(context, rootNavigator: true).context;
    try {
      return await files.save(
        title: title,
        fileName: fileName,
        bytes: Uint8List.fromList(bytes),
        mimeType: mimeType,
      );
    } on Exception catch (e) {
      // 只记类型：异常信息里可能有路径
      log.warning('导出的文件没存上：${e.runtimeType}');
      if (toastAt.mounted) {
        AppToast.show(
          toastAt,
          l10n.authenticator_exportFailed,
          icon: AppIcons.warningCircle,
        );
      }
      return false;
    }
  }

  void _toastExported(BuildContext context, String name) {
    if (!context.mounted) return;
    AppToast.show(
      Navigator.of(context, rootNavigator: true).context,
      context.l10n.authenticator_exported(name),
      icon: AppIcons.checkCircle,
    );
  }

  String _today(WidgetRef ref) {
    final d = ref.read(authenticatorClockProvider)().toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)}';
  }

  /// Mosaic 加密备份：存好了记下「上次备份」
  Future<void> _export(
    BuildContext context,
    WidgetRef ref,
    VaultData data,
  ) async {
    final l10n = context.l10n;
    final status = ref.read(backupStatusProvider.notifier);
    final iterations = ref.read(backupIterationsProvider);
    final name = MosaicBackup.fileName(
      ref.read(authenticatorClockProvider)().toLocal(),
    );
    final count = data.active.length;
    final bytes = await showEncryptExportSheet(
      context,
      title: l10n.authenticator_exportBackup,
      message: l10n.authenticator_exportBackupMessage(count),
      count: count,
      encrypt: (password) =>
          MosaicBackup.export(data, password, iterations: iterations),
    );
    if (bytes == null || !context.mounted) return;
    final saved = await _save(
      context,
      ref,
      title: l10n.authenticator_exportBackup,
      fileName: name,
      bytes: bytes,
    );
    if (!saved) return;
    await status.recordBackup();
    if (context.mounted) _toastExported(context, name);
  }

  /// 栖钥加密备份：只带有验证码的。**不算备份**（没有密码、备注）
  Future<void> _exportQuietKey(
    BuildContext context,
    WidgetRef ref,
    VaultData data,
  ) async {
    final l10n = context.l10n;
    final iterations = ref.read(quietKeyIterationsProvider);
    final name = l10n.authenticator_quietKeyFileName(_today(ref));
    final count = data.active.where((e) => e.otp != null).length;
    final bytes = await showEncryptExportSheet(
      context,
      title: l10n.authenticator_exportQuietKey,
      message: l10n.authenticator_exportQuietKeyMessage(count),
      count: count,
      encrypt: (password) => QuietKey.exportEncrypted(
        data.active,
        password,
        iterations: iterations,
      ),
    );
    if (bytes == null || !context.mounted) return;
    final saved = await _save(
      context,
      ref,
      title: l10n.authenticator_exportQuietKey,
      fileName: name,
      bytes: bytes,
    );
    if (saved && context.mounted) _toastExported(context, name);
  }

  /// 验证链接 TXT：明文，先提醒
  Future<void> _exportUris(
    BuildContext context,
    WidgetRef ref,
    VaultData data,
  ) async {
    final l10n = context.l10n;
    final ok = await confirmVaultAction(
      context,
      title: l10n.authenticator_exportUrisConfirmTitle,
      message: l10n.authenticator_exportUrisConfirmMessage,
      confirmLabel: l10n.authenticator_exportAnyway,
      icon: AppIcons.downloadSimple,
    );
    if (!ok || !context.mounted) return;
    final name = l10n.authenticator_urisFileName(_today(ref));
    final saved = await _save(
      context,
      ref,
      title: l10n.authenticator_exportUris,
      fileName: name,
      bytes: utf8.encode(QuietKey.exportUris(data.active)),
      mimeType: 'text/plain',
    );
    if (saved && context.mounted) _toastExported(context, name);
  }

  ImportContext _importContext(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return ImportContext(
      newId: ref.read(authenticatorIdProvider),
      now: ref.read(authenticatorClockProvider)().toUtc(),
      newName: (n) => n == null
          ? l10n.authenticator_newAccount
          : l10n.authenticator_newAccountN(n),
    );
  }

  Future<void> _importFile(BuildContext context, WidgetRef ref) =>
      _guardImport(context, ref, () async {
        final l10n = context.l10n;
        final file = await ref
            .read(backupFilesProvider)
            .pick(title: l10n.authenticator_importFile);
        if (file == null || !context.mounted) return;
        if ((file.length ?? 0) > maxImportFileBytes) {
          throw const ImportException(ImportProblem.tooLarge);
        }
        final bytes = await file.read();
        if (!context.mounted) return;
        final detected = detectImportFile(
          bytes,
          _importContext(context, ref),
          fileName: file.name,
        );
        await _runImport(context, ref, detected, file.name, fromFile: true);
      });

  Future<void> _importPasted(BuildContext context, WidgetRef ref) =>
      _guardImport(context, ref, () async {
        final text = await showPasteImportSheet(context);
        if (text == null || !context.mounted) return;
        final detected = detectImportText(text, _importContext(context, ref));
        await _runImport(
          context,
          ref,
          detected,
          context.l10n.authenticator_pastedContent,
        );
      });

  /// 导入不了（[ImportException]）时说明为什么；选文件、读文件出错（没权限、被占着……）说「读不了」
  Future<void> _guardImport(
    BuildContext context,
    WidgetRef ref,
    Future<void> Function() body,
  ) async {
    final log = ref.read(moduleContextProvider(authenticatorModuleId)).log;
    try {
      await body();
    } on ImportException catch (e) {
      // 只有问题的种类、第几行，没有内容
      log.info('导入不了：$e');
      if (context.mounted) await _showProblem(context, e);
    } on Exception catch (e) {
      // FileSystemException、PlatformException 等：只记类型（信息里可能有路径）
      log.warning('读不了要导入的文件：${e.runtimeType}');
      if (context.mounted) {
        await _showProblem(
          context,
          const ImportException(ImportProblem.unreadable),
        );
      }
    }
  }

  /// 认出来以后：要密码的先输密码 → 预览 → 导入。[fromFile]：选的文件（浏览器的 CSV 要提醒删掉）
  Future<void> _runImport(
    BuildContext context,
    WidgetRef ref,
    DetectedImport detected,
    String label, {
    bool fromFile = false,
  }) async {
    final l10n = context.l10n;
    final controller = ref.read(vaultControllerProvider.notifier);
    final log = ref.read(moduleContextProvider(authenticatorModuleId)).log;
    final toastAt = Navigator.of(context, rootNavigator: true).context;
    final importContext = _importContext(context, ref);
    final mosaic = detected.source == ImportSource.mosaicBackup;
    final entries = switch (detected) {
      PlainImport(:final entries) => entries,
      final SealedImport sealed => await showImportPasswordSheet(
        context,
        title: mosaic
            ? l10n.authenticator_enterBackupPassword
            : l10n.authenticator_enterQuietKeyPassword,
        message: mosaic
            ? l10n.authenticator_enterBackupPasswordMessage(label)
            : l10n.authenticator_enterQuietKeyPasswordMessage(label),
        open: (password) => openSealedImport(sealed, password, importContext),
      ),
    };
    final data = ref.read(vaultControllerProvider).value?.data;
    if (entries == null || data == null || !context.mounted) return;
    final source = detected.source;
    final plan = planImport(
      data,
      entries,
      // 没有分组时写成从哪来的（「栖钥」「Chrome」……），导完了好检查；Mosaic 备份是恢复，原样放回来
      defaultGroup: switch (source) {
        ImportSource.mosaicBackup => null,
        ImportSource.quietKey => l10n.authenticator_quietKeyGroup,
        ImportSource.chrome => l10n.authenticator_chromeGroup,
        ImportSource.edge => l10n.authenticator_edgeGroup,
        ImportSource.firefox => l10n.authenticator_firefoxGroup,
        ImportSource.browser => l10n.authenticator_browserGroup,
      },
      matchPasswords: source.isBrowser,
    );
    if (!await showImportPreviewSheet(
      context,
      plan: plan,
      deleteFileHint: fromFile && source.isBrowser,
    )) {
      return;
    }
    await controller.importPlan(plan);
    log.info(
      '导入了（${detected.source.name}）：新加 ${plan.added.length}，'
      '补验证码 ${plan.otpFills.length}，跳过 ${plan.skipped.length}',
    );
    if (toastAt.mounted) {
      AppToast.show(
        toastAt,
        plan.otpFills.isEmpty
            ? l10n.authenticator_imported(plan.added.length)
            : l10n.authenticator_importedWithFills(
                plan.added.length,
                plan.otpFills.length,
              ),
        icon: AppIcons.checkCircle,
      );
    }
  }

  Future<void> _showProblem(BuildContext context, ImportException problem) =>
      showAppSheet<void>(
        context,
        builder: (context) => AppSheetBody(
          title: context.l10n.authenticator_importFailed,
          message: importProblemMessage(context, problem),
          actions: [
            AppButton(
              label: context.l10n.authenticator_dismiss,
              variant: AppButtonVariant.primary,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      );
}
