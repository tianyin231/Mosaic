import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/platform/file_launcher.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/empty_state.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/files/domain/file_entry.dart';
import 'package:mosaic/modules/files/domain/file_format.dart';
import 'package:mosaic/modules/files/domain/file_paths.dart';
import 'package:mosaic/modules/files/ui/controllers/places_providers.dart';
import 'package:mosaic/modules/files/ui/files_texts.dart';
import 'package:mosaic/modules/files/ui/widgets/file_actions.dart';
import 'package:mosaic/modules/files/ui/widgets/file_icon.dart';
import 'package:mosaic/modules/files/ui/widgets/files_notice.dart';

/// 还不能预览的文件：大图标、类型、大小、修改时间、位置，和「用默认应用打开」等按钮。
/// 也用在文件找不到的时候（显示「找不到文件」）。
class FileInfoView extends ConsumerWidget {
  const FileInfoView({super.key, required this.path});

  final String path;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return switch (ref.watch(fileInfoProvider(path))) {
      AsyncData(:final value?) => _Info(entry: value),
      AsyncData() || AsyncError() => EmptyState(
        icon: AppIcons.warningCircle,
        title: context.l10n.files_missingShort,
        message: path,
      ),
      _ => const DelayedReading(),
    };
  }
}

class _Info extends ConsumerWidget {
  const _Info({required this.entry});

  final FileEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final l10n = context.l10n;
    final e = entry;
    final launcher = ref.watch(fileLauncherProvider);
    final label = t.text.callout.copyWith(color: t.colors.textSecondary);
    TableRow row(String k, String v) => TableRow(
      children: [
        Padding(
          padding: const EdgeInsets.only(
            right: AppSpacing.lg,
            bottom: AppSpacing.xs,
          ),
          child: Text(k, style: label),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
          child: Text(v, style: t.text.callout),
        ),
      ],
    );
    return SingleChildScrollView(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppLayout.readableMaxWidth,
          ),
          child: Column(
            children: [
              const SizedBox(height: AppSpacing.xxl),
              FileIcon(
                entry: e,
                size: FileBrowserSizes.infoIcon,
                thumbnail: true,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(e.name, textAlign: TextAlign.center, style: t.text.headline),
              Text(fileKindLabel(context, e), style: label),
              const SizedBox(height: AppSpacing.lg),
              Table(
                defaultColumnWidth: const IntrinsicColumnWidth(),
                children: [
                  if (!e.isDir) row(l10n.files_infoSize, formatBytes(e.size)),
                  row(
                    l10n.files_infoModified,
                    formatModified(context, e.modifiedMs),
                  ),
                  row(
                    l10n.files_infoLocation,
                    FilePaths.parentOf(e.path) ?? e.path,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(l10n.files_previewUnsupported, style: label),
              const SizedBox(height: AppSpacing.lg),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                alignment: WrapAlignment.center,
                children: [
                  if (launcher.supported)
                    AppButton(
                      label: l10n.files_openDefault,
                      icon: AppIcons.arrowSquareOut,
                      variant: AppButtonVariant.primary,
                      onPressed: () =>
                          unawaited(openWithSystem(context, ref, e.path)),
                    ),
                  if (launcher.supported)
                    AppButton(
                      label: revealLabel(context),
                      icon: AppIcons.folderOpen,
                      onPressed: () => unawaited(launcher.reveal(e.path)),
                    ),
                  AppButton(
                    label: l10n.files_copyPath,
                    icon: AppIcons.copy,
                    onPressed: () => unawaited(copyPath(context, e.path)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
