import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/empty_state.dart';
import 'package:mosaic/design/components/list_tile.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/tokens/motion.dart';
import 'package:mosaic/core/utils/pinyin.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/music/data/library_index.dart';
import 'package:mosaic/modules/music/domain/library_files.dart';
import 'package:mosaic/modules/music/ui/controllers/browse_providers.dart';
import 'package:mosaic/modules/music/ui/controllers/music_providers.dart';
import 'package:mosaic/modules/music/ui/controllers/playlist_providers.dart';
import 'package:mosaic/modules/music/ui/music_routes.dart';
import 'package:mosaic/modules/music/ui/pages/music_page_frame.dart';
import 'package:mosaic/modules/music/ui/widgets/add_music_folder.dart';
import 'package:mosaic/modules/music/ui/widgets/browse_header.dart';
import 'package:mosaic/modules/music/ui/widgets/library_grids.dart';
import 'package:mosaic/modules/music/ui/widgets/song_list.dart';
import 'package:mosaic/modules/music/ui/widgets/track_actions.dart';

/// 「1,234 首 · 80 小时 20 分钟」里的时长部分
String totalDuration(BuildContext context, int ms) {
  final l10n = context.l10n;
  final minutes = (ms / 60000).round();
  return minutes >= 60
      ? l10n.music_metaHours(minutes ~/ 60, minutes % 60)
      : l10n.music_metaMinutes(minutes);
}

/// 曲库（P2-5）：歌曲 / 专辑 / 艺人 / 文件夹 / 歌单（P2-12）五种视图，地址是 `/music/<视图>`。
///
/// 电脑上（完整侧栏）在侧栏「音乐」下面切换视图；窄窗口和手机上用页面里的分段控件。
class MusicBrowsePage extends ConsumerWidget {
  const MusicBrowsePage({super.key, required this.view});

  final MusicView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final folders = ref.watch(musicSettingsProvider.select((s) => s.folders));
    if (folders.isEmpty) return const _EmptyLibrary();

    final l10n = context.l10n;
    final index = ref.watch(libraryIndexProvider).value ?? LibraryIndex.empty;
    final query = ref.watch(musicQueryProvider).trim();

    final (String meta, List<Widget> slivers) = switch (view) {
      MusicView.songs => () {
        final songs = ref.watch(visibleSongsProvider);
        return (
          '${l10n.music_metaSongs(songs.length)} · '
              '${totalDuration(context, songs.fold(0, (s, t) => s + t.row.durationMs))}',
          [
            SongListSliver(tracks: songs, sortable: true),
            if (songs.isEmpty && query.isNotEmpty)
              MusicNotice(l10n.music_noResults(query)),
          ],
        );
      }(),
      MusicView.albums => () {
        final albums = ref.watch(visibleAlbumsProvider);
        return (
          l10n.music_metaAlbums(albums.length),
          [
            AlbumGridSliver(albums: albums),
            if (albums.isEmpty && query.isNotEmpty)
              MusicNotice(l10n.music_noResults(query)),
          ],
        );
      }(),
      MusicView.artists => () {
        final artists = ref.watch(visibleArtistsProvider);
        return (
          l10n.music_metaArtists(artists.length),
          [
            ArtistGridSliver(artists: artists),
            if (artists.isEmpty && query.isNotEmpty)
              MusicNotice(l10n.music_noResults(query)),
          ],
        );
      }(),
      MusicView.playlists => () {
        final lists = ref.watch(visiblePlaylistsProvider);
        final q = query.toLowerCase();
        // 搜索时「我喜欢」也按名字对一下；「新建歌单」只在不搜索时显示
        final favorites =
            q.isEmpty || PinyinText.of(l10n.music_favorites).matches(q)
            ? ref.watch(favoritesPlaylistProvider)
            : null;
        return (
          l10n.music_metaPlaylists(ref.watch(userPlaylistsProvider).length),
          [
            PlaylistGridSliver(
              favorites: favorites,
              playlists: lists,
              showCreate: q.isEmpty,
            ),
            if (favorites == null && lists.isEmpty)
              MusicNotice(l10n.music_noResults(query)),
          ],
        );
      }(),
      MusicView.folders => (
        l10n.music_metaFolders(folders.length),
        [
          SliverList.list(
            children: [
              // 标题是文件夹名，整条路径放在几首后面（以前整条路径当标题，又长又难认，UI-5）
              for (final f in folders)
                AppListTile(
                  icon: AppIcons.folderSimple,
                  title: fileNameOf(f),
                  subtitle: [
                    l10n.music_metaSongs(index.countUnder(f)),
                    f,
                  ].join(' · '),
                  trailing: const Icon(AppIcons.caretRight),
                  onTap: () => openMusicPage(context, folderLocation(f)),
                ),
            ],
          ),
        ],
      ),
    };

    // 五种视图是同一个页面：换视图时新内容淡入（key 跟着视图变，动画重新开始，
    // 每个视图也有自己的滚动位置）。不用交叉淡化，免得两层内容叠在一起
    return TweenAnimationBuilder<double>(
      key: ValueKey(view),
      tween: Tween(begin: 0, end: 1),
      duration: AppMotion.standard,
      builder: (context, v, child) => Opacity(opacity: v, child: child),
      child: MusicPageFrame(
        header: BrowseHeader(
          view: view,
          meta: meta,
          actions: view == MusicView.songs
              ? PlayAllButtons(tracks: ref.watch(visibleSongsProvider))
              : null,
        ),
        slivers: slivers,
      ),
    );
  }
}

class _EmptyLibrary extends ConsumerWidget {
  const _EmptyLibrary();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    // SafeArea：手机布局下避开底部的 Dock
    return SafeArea(
      child: EmptyState(
        icon: AppIcons.musicNotes,
        title: l10n.music_emptyTitle,
        message: l10n.music_emptyMessage,
        action: AppButton(
          label: l10n.music_addFolder,
          icon: AppIcons.plus,
          variant: AppButtonVariant.primary,
          onPressed: () => unawaited(addMusicFolder(context, ref)),
        ),
      ),
    );
  }
}
