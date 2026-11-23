import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/design/components/list_tile.dart';
import 'package:mosaic/design/components/page_header.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/music/domain/library_files.dart';
import 'package:mosaic/modules/music/ui/controllers/browse_providers.dart';
import 'package:mosaic/modules/music/ui/music_routes.dart';
import 'package:mosaic/modules/music/ui/pages/music_page_frame.dart';
import 'package:mosaic/modules/music/ui/widgets/song_list.dart';
import 'package:mosaic/modules/music/ui/widgets/track_actions.dart';

/// 文件夹页 `/music/folders/open?path=...`：这一层的子文件夹 + 直接放在这里的歌。
class FolderPage extends ConsumerWidget {
  const FolderPage({super.key, required this.path});

  final String path;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final index = ref.watch(libraryIndexProvider).value;
    final subfolders = index?.subfolders(path) ?? const <String>[];
    final tracks = index?.folderTracks[path] ?? const [];
    return MusicPageFrame(
      header: AppPageHeader(title: fileNameOf(path), subtitle: path),
      slivers: [
        if (subfolders.isNotEmpty)
          SliverPadding(
            padding: const EdgeInsets.only(bottom: AppSpacing.lg),
            sliver: SliverList.list(
              children: [
                for (final f in subfolders)
                  AppListTile(
                    icon: AppIcons.folderSimple,
                    title: fileNameOf(f),
                    subtitle: l10n.music_metaSongs(index!.countUnder(f)),
                    trailing: const Icon(AppIcons.caretRight),
                    onTap: () => context.push(folderLocation(f)),
                  ),
              ],
            ),
          ),
        if (tracks.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: PlayAllButtons(tracks: tracks),
            ),
          ),
          SongListSliver(tracks: tracks),
        ],
        if (index != null && subfolders.isEmpty && tracks.isEmpty)
          MusicNotice(l10n.music_folderEmpty),
      ],
    );
  }
}
