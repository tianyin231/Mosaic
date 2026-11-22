import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/platform/audio_access.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/sheet.dart';
import 'package:mosaic/design/components/toast.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/music/domain/library_files.dart';
import 'package:mosaic/modules/music/ui/controllers/music_providers.dart';

/// 「添加音乐文件夹」：先要权限（安卓），再让用户选文件夹，加进曲库并开始扫描。
///
/// 曲库空状态和设置分区都用它。
Future<void> addMusicFolder(BuildContext context, WidgetRef ref) async {
  final l10n = context.l10n;
  final access = await ref.read(audioAccessProvider).request();
  if (!context.mounted) return;
  switch (access) {
    case AudioAccess.granted:
      break;
    case AudioAccess.denied:
      AppToast.show(context, l10n.music_permissionDenied);
      return;
    case AudioAccess.permanentlyDenied:
      await _explainPermission(context, ref);
      return;
  }

  final uri = await ref.read(pickMusicFolderProvider)(
    l10n.music_chooseFolderTitle,
  );
  if (uri == null || !context.mounted) return;
  final path = folderPathFromUri(uri);
  if (path == null) {
    AppToast.show(context, l10n.music_folderUnsupported);
    return;
  }
  final added = await ref.read(musicSettingsProvider.notifier).addFolder(path);
  if (!context.mounted) return;
  AppToast.show(
    context,
    added ? l10n.music_folderAdded : l10n.music_folderAlreadyAdded,
    icon: added ? AppIcons.checkCircle : null,
  );
}

Future<void> _explainPermission(BuildContext context, WidgetRef ref) {
  return showAppSheet<void>(
    context,
    builder: (context) {
      final t = context.tokens;
      final l10n = context.l10n;
      return Padding(
        padding: EdgeInsets.all(t.density.cardPadding),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.music_permissionTitle, style: t.text.headline),
            const SizedBox(height: AppSpacing.sm),
            Text(
              l10n.music_permissionMessage,
              style: t.text.body.copyWith(color: t.colors.textSecondary),
            ),
            const SizedBox(height: AppSpacing.xl),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                AppButton(
                  label: l10n.common_cancel,
                  onPressed: () => Navigator.of(context).pop(),
                ),
                const SizedBox(width: AppSpacing.sm),
                AppButton(
                  label: l10n.music_openSettings,
                  variant: AppButtonVariant.primary,
                  onPressed: () {
                    Navigator.of(context).pop();
                    unawaited(ref.read(audioAccessProvider).openSettings());
                  },
                ),
              ],
            ),
          ],
        ),
      );
    },
  );
}
