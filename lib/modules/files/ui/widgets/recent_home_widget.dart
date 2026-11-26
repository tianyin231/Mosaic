import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/home_widget_card.dart';
import 'package:mosaic/design/components/list_tile.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/files/domain/file_entry.dart';
import 'package:mosaic/modules/files/domain/file_paths.dart';
import 'package:mosaic/modules/files/ui/controllers/files_actions.dart';
import 'package:mosaic/modules/files/ui/controllers/files_prefs.dart';
import 'package:mosaic/modules/files/ui/files_routes.dart';
import 'package:mosaic/modules/files/ui/files_texts.dart';
import 'package:mosaic/modules/files/ui/widgets/file_icon.dart';

/// 首页小组件「最近文件」（P3-6）：最近 5 个文件，点了直接打开（音频交给音乐）。
/// 只读设置，不用初始化模块；没有看过的文件时给一个「打开文件」按钮
class RecentFilesHomeWidget extends ConsumerWidget {
  const RecentFilesHomeWidget({super.key});

  static const int count = 5;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final l10n = context.l10n;
    final recent = ref.watch(filesPrefsProvider.select((p) => p.recent));
    final Widget child;
    if (recent.isEmpty) {
      child = Row(
        children: [
          Expanded(
            child: Text(
              l10n.files_recentWidgetEmpty,
              style: t.text.callout.copyWith(color: t.colors.textSecondary),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          AppButton(
            label: l10n.files_openFiles,
            icon: AppIcons.folderOpen,
            onPressed: () => context.go(FilesView.places.location),
          ),
        ],
      );
    } else {
      child = Column(
        children: [
          for (final r in recent.take(count))
            AppListTile(
              leading: FileIcon(
                entry: FileEntry(
                  name: FilePaths.nameOf(r.path),
                  path: r.path,
                  isDir: false,
                ),
                size: AppIconSizes.list,
              ),
              title: FilePaths.nameOf(r.path),
              trailing: Text(formatModified(context, r.openedAtMs)),
              onTap: () => FilesActions.openFile(context, r.path),
            ),
        ],
      );
    }
    return HomeWidgetCard(
      title: l10n.files_recentWidgetTitle,
      trailing: recent.isEmpty
          ? null
          : AppIconButton(
              icon: AppIcons.caretRight,
              tooltip: l10n.files_viewRecent,
              onPressed: () => context.go(FilesView.recent.location),
            ),
      child: child,
    );
  }
}
