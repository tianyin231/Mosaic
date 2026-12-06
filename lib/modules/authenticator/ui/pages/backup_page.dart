import 'dart:async';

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
import 'package:mosaic/modules/authenticator/domain/mosaic_backup.dart';
import 'package:mosaic/modules/authenticator/domain/vault_data.dart';
import 'package:mosaic/modules/authenticator/domain/vault_import.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/backup_prefs.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/vault_controller.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/backup_sheets.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/page_frame.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/vault_problem_view.dart';

/// 导入导出（`/authenticator/backup`，模块说明第 3 节）：上次备份是哪天、导出 Mosaic 加密备份、
/// 从文件导入（P6-6a 只认 Mosaic 加密备份；栖钥、浏览器 CSV 在 P6-6b、6c）。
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
                onPressed: () => unawaited(_import(context, ref)),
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

  Future<void> _export(
    BuildContext context,
    WidgetRef ref,
    VaultData data,
  ) async {
    final l10n = context.l10n;
    final files = ref.read(backupFilesProvider);
    final status = ref.read(backupStatusProvider.notifier);
    final log = ref.read(moduleContextProvider(authenticatorModuleId)).log;
    final name = MosaicBackup.fileName(
      ref.read(authenticatorClockProvider)().toLocal(),
    );
    final bytes = await showExportBackupSheet(context, data: data);
    if (bytes == null || !context.mounted) return;
    final toastAt = Navigator.of(context, rootNavigator: true).context;
    final bool saved;
    try {
      saved = await files.save(
        title: l10n.authenticator_exportBackup,
        fileName: name,
        bytes: bytes,
      );
    } on Exception catch (e) {
      // 只记类型：异常信息里可能有路径，没有密码（密码早就不在了）
      log.warning('备份没存上：${e.runtimeType}');
      if (toastAt.mounted) {
        AppToast.show(
          toastAt,
          l10n.authenticator_exportFailed,
          icon: AppIcons.warningCircle,
        );
      }
      return;
    }
    if (!saved) return; // 另存为点了取消
    await status.recordBackup();
    if (toastAt.mounted) {
      AppToast.show(
        toastAt,
        l10n.authenticator_exported(name),
        icon: AppIcons.checkCircle,
      );
    }
  }

  Future<void> _import(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final files = ref.read(backupFilesProvider);
    final controller = ref.read(vaultControllerProvider.notifier);
    final log = ref.read(moduleContextProvider(authenticatorModuleId)).log;
    final toastAt = Navigator.of(context, rootNavigator: true).context;
    try {
      final file = await files.pick(title: l10n.authenticator_importFile);
      if (file == null || !context.mounted) return;
      if ((file.length ?? 0) > maxImportFileBytes) {
        throw const ImportException(ImportProblem.tooLarge);
      }
      final sealed = MosaicBackup.fromFile(await file.read());
      if (!context.mounted) return;
      final entries = await showBackupPasswordSheet(
        context,
        sealed: sealed,
        fileName: file.name,
      );
      final data = ref.read(vaultControllerProvider).value?.data;
      if (entries == null || data == null || !context.mounted) return;
      final plan = planImport(data, entries);
      if (!await showImportPreviewSheet(context, plan: plan)) return;
      await controller.importPlan(plan);
      log.info(
        '导入了 Mosaic 备份：新加 ${plan.added.length}，补验证码 ${plan.otpFills.length}，'
        '跳过 ${plan.skipped.length}',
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
    } on ImportException catch (e) {
      log.info('导入不了：${e.problem.name}');
      if (context.mounted) await _showProblem(context, e.problem);
    } on Exception catch (e) {
      // 读文件出错（FileSystemException 等）：只记类型
      log.warning('读不了要导入的文件：${e.runtimeType}');
      if (context.mounted) {
        await _showProblem(context, ImportProblem.unreadable);
      }
    }
  }

  Future<void> _showProblem(BuildContext context, ImportProblem problem) =>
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
