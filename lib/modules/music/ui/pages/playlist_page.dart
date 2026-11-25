import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/context_menu.dart';
import 'package:mosaic/design/components/list_tile.dart';
import 'package:mosaic/design/components/page_header.dart';
import 'package:mosaic/design/components/pressable.dart';
import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/design/tokens/typography.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/music/data/music_player.dart';
import 'package:mosaic/modules/music/ui/controllers/browse_providers.dart';
import 'package:mosaic/modules/music/ui/controllers/music_providers.dart';
import 'package:mosaic/modules/music/ui/controllers/player_providers.dart';
import 'package:mosaic/modules/music/ui/controllers/playlist_providers.dart';
import 'package:mosaic/modules/music/ui/pages/album_page.dart';
import 'package:mosaic/modules/music/ui/pages/browse_page.dart';
import 'package:mosaic/modules/music/ui/pages/music_page_frame.dart';
import 'package:mosaic/modules/music/ui/widgets/library_grids.dart';
import 'package:mosaic/modules/music/ui/widgets/playlist_actions.dart';
import 'package:mosaic/modules/music/ui/widgets/song_list.dart';
import 'package:mosaic/modules/music/ui/widgets/song_row.dart';
import 'package:mosaic/modules/music/ui/widgets/track_actions.dart';
import 'package:mosaic/modules/music/ui/widgets/track_cover.dart';

/// 歌单页 `/music/playlists/:id`（P2-12）：封面、名字、几首和总时长、播放 / 随机；
/// 自己建的歌单可以拖动排序（电脑拖手柄，手机长按拖）、改名、删除、移出歌。
///
/// 「我喜欢」（id 是 [favoritesPlaylistId]）按收藏的时间排（最近的在前），不能拖动。
/// 曲库里找不到的歌显示成灰色「找不到文件」，不进播放队列。
class PlaylistPage extends ConsumerWidget {
  const PlaylistPage({super.key, required this.playlistId});

  final String playlistId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final playlist = ref.watch(playlistDetailProvider(playlistId));
    if (playlist == null) {
      final loading = ref.watch(playlistsLoadingProvider);
      return MusicPageFrame(
        header: AppPageHeader(title: l10n.music_kindPlaylist),
        slivers: [if (!loading) MusicNotice(l10n.music_playlistMissing)],
      );
    }
    return MusicPageFrame(
      header: _PlaylistHeader(playlist: playlist),
      slivers: [
        if (playlist.items.isEmpty)
          MusicNotice(
            playlist.isFavorites
                ? l10n.music_favoritesEmpty
                : l10n.music_playlistEmpty,
          )
        else
          _PlaylistSongs(playlist: playlist),
      ],
    );
  }
}

class _PlaylistHeader extends ConsumerWidget {
  const _PlaylistHeader({required this.playlist});

  final ResolvedPlaylist playlist;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final l10n = context.l10n;
    final mobile = t.formFactor == FormFactor.mobile;
    final library = ref.watch(musicLibraryProvider);
    final size = mobile ? CoverSizes.detailMobile : CoverSizes.detailDesktop;
    return DetailHeader(
      cover: PlaylistCover(
        playlist: playlist,
        library: library,
        size: size,
        radius: t.radii.lg,
        shadow: true,
      ),
      kind: l10n.music_kindPlaylist,
      title: playlist.isFavorites ? l10n.music_favorites : playlist.name ?? '',
      meta: [
        l10n.music_metaSongs(playlist.items.length),
        totalDuration(context, playlist.durationMs),
      ].join(' · '),
      actions: Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          PlayAllButtons(tracks: playlist.playable, playLabel: l10n.music_play),
          if (!playlist.isFavorites)
            Builder(
              builder: (context) => AppIconButton(
                icon: AppIcons.dotsThree,
                tooltip: l10n.music_more,
                onPressed: () => unawaited(_openMenu(context, ref)),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _openMenu(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final box = context.findRenderObject()! as RenderBox;
    return showAppMenu(
      context,
      position: box.localToGlobal(Offset(0, box.size.height)),
      entries: [
        AppMenuItem(
          label: l10n.music_renamePlaylist,
          icon: AppIcons.pencilSimple,
          onSelected: () => unawaited(renamePlaylist(context, ref, playlist)),
        ),
        AppMenuItem(
          label: l10n.music_deletePlaylist,
          icon: AppIcons.trash,
          destructive: true,
          onSelected: () => unawaited(() async {
            // 删掉后这个页面马上变成「找不到」，先拿好路由
            final router = GoRouter.of(context);
            if (await deletePlaylist(context, ref, playlist)) {
              router.go(MusicView.playlists.location);
            }
          }()),
        ),
      ],
    );
  }
}

/// 歌单里的歌。自己建的歌单可以拖动排序：松手后先按新顺序显示，数据库写好再换成正式的
class _PlaylistSongs extends ConsumerStatefulWidget {
  const _PlaylistSongs({required this.playlist});

  final ResolvedPlaylist playlist;

  @override
  ConsumerState<_PlaylistSongs> createState() => _PlaylistSongsState();
}

class _PlaylistSongsState extends ConsumerState<_PlaylistSongs> {
  // 拖动后、数据库还没写好时的顺序
  List<PlaylistTrack>? _dragged;

  @override
  void didUpdateWidget(_PlaylistSongs old) {
    super.didUpdateWidget(old);
    if (!identical(old.playlist, widget.playlist)) _dragged = null;
  }

  void _reorder(int from, int to) {
    final items = [...(_dragged ?? widget.playlist.items)];
    final moved = items.removeAt(from);
    items.insert(to, moved);
    setState(() => _dragged = items);
    unawaited(
      ref
          .read(playlistStoreProvider)
          .move(widget.playlist.id, moved.entryId!, to),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final mobile = t.formFactor == FormFactor.mobile;
    final library = ref.watch(musicLibraryProvider);
    final player = ref.watch(musicPlayerProvider);
    final playlist = widget.playlist;
    final items = _dragged ?? playlist.items;
    final reorderable = !playlist.isFavorites;

    // 只有找得到的歌进播放队列；记下每一行在队列里是第几首
    final playable = [
      for (final i in items)
        if (i.track != null) i.track!,
    ];
    final playIndex = <int>[];
    var n = 0;
    for (final i in items) {
      playIndex.add(i.track == null ? -1 : n++);
    }

    final cover = mobile ? CoverSizes.listMobile : CoverSizes.listDesktop;
    final row = mobile ? t.density.mobileListRow : t.density.desktopListRow;
    final extent = row > cover + AppSpacing.xs * 2
        ? row
        : cover + AppSpacing.xs * 2;

    Widget buildRow(BuildContext context, int i) {
      final item = items[i];
      final remove = _removeAction(item);
      final Widget content = item.track == null
          ? _MissingRow(item: item, number: i + 1, onRemove: remove)
          : ValueListenableBuilder<PlayerState>(
              valueListenable: player.state,
              builder: (context, state, _) {
                final data = SongRowData(
                  list: playable,
                  index: playIndex[i],
                  library: library,
                  current: state.track?.path == item.track!.row.path,
                  playing: state.playing,
                  // 「我喜欢」的菜单里本来就有「取消收藏」
                  onRemove: playlist.isFavorites ? null : remove,
                );
                return mobile
                    ? MobileSongRow(
                        data: data,
                        showAlbum: true,
                        longPressMenu: !reorderable,
                      )
                    : DesktopSongRow(
                        data: data,
                        number: i + 1,
                        showAlbum: true,
                      );
              },
            );
      final key = ValueKey(item.entryId ?? item.trackKey);
      if (!reorderable) return KeyedSubtree(key: key, child: content);
      return _DragRow(key: key, index: i, mobile: mobile, child: content);
    }

    final Widget list = reorderable
        ? SliverReorderableList(
            itemCount: items.length,
            itemExtent: extent,
            onReorderItem: _reorder,
            proxyDecorator: (child, index, animation) => AppSurface(
              radius: t.radii.md,
              color: t.colors.bgElevated,
              shadows: t.shadows.floating,
              child: child,
            ),
            itemBuilder: buildRow,
          )
        : SliverFixedExtentList(
            itemExtent: extent,
            delegate: SliverChildBuilderDelegate(
              buildRow,
              childCount: items.length,
            ),
          );
    if (mobile) return list;
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: SongTableHeader(
            sortable: false,
            showAlbum: true,
            handle: reorderable,
          ),
        ),
        list,
      ],
    );
  }

  /// 「我喜欢」里是取消收藏，别的歌单是从歌单里移出
  VoidCallback _removeAction(PlaylistTrack item) {
    final store = ref.read(playlistStoreProvider);
    final id = item.entryId;
    if (id == null) {
      return () => unawaited(store.setFavorite(item.trackKey, favorite: false));
    }
    return () => unawaited(store.removeFromPlaylist([id]));
  }
}

/// 能拖动的一行：电脑上前面有手柄（按住手柄拖），手机上长按整行拖
class _DragRow extends StatelessWidget {
  const _DragRow({
    super.key,
    required this.index,
    required this.mobile,
    required this.child,
  });

  final int index;
  final bool mobile;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (mobile) {
      return ReorderableDelayedDragStartListener(index: index, child: child);
    }
    final t = context.tokens;
    return Row(
      children: [
        ReorderableDragStartListener(
          index: index,
          child: Semantics(
            label: context.l10n.music_dragToReorder,
            child: MouseRegion(
              cursor: SystemMouseCursors.grab,
              child: SizedBox(
                width: SongColumns.handle,
                child: Icon(
                  AppIcons.dotsSixVertical,
                  size: AppIconSizes.list,
                  color: t.colors.textTertiary,
                ),
              ),
            ),
          ),
        ),
        Expanded(child: child),
      ],
    );
  }
}

/// 曲库里找不到的歌：灰色，名字从 track_key 里取（「标题|艺人|专辑|秒数」，都是小写）
class _MissingRow extends StatelessWidget {
  const _MissingRow({
    required this.item,
    required this.number,
    required this.onRemove,
  });

  final PlaylistTrack item;
  final int number;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = t.colors;
    final l10n = context.l10n;
    final mobile = t.formFactor == FormFactor.mobile;
    final parts = item.trackKey.split('|');
    // 从右往左取，标题里有「|」也不会错位
    final seconds = parts.length >= 4 ? int.tryParse(parts.last) : null;
    final artist = parts.length >= 4 ? parts[parts.length - 3] : '';
    final title = parts.length >= 4
        ? parts.sublist(0, parts.length - 3).join('|')
        : item.trackKey;
    final removeButton = AppIconButton(
      icon: AppIcons.x,
      tooltip: item.entryId == null
          ? l10n.music_unfavorite
          : l10n.music_removeFromPlaylist,
      size: mobile ? null : SongColumns.more,
      onPressed: onRemove,
    );

    if (mobile) {
      return Row(
        children: [
          Expanded(
            child: DisabledFade(
              disabled: true,
              child: AppListTile(
                title: title,
                subtitle: artist.isEmpty
                    ? l10n.music_fileMissing
                    : '${l10n.music_fileMissing} · $artist',
                leading: const TrackCover(
                  file: null,
                  size: CoverSizes.listMobile,
                ),
              ),
            ),
          ),
          removeButton,
        ],
      );
    }

    final style = t.text.callout.copyWith(color: c.textTertiary);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: Row(
        children: [
          SizedBox(
            width: SongColumns.number,
            child: Text(
              '$number',
              textAlign: TextAlign.center,
              style: style.copyWith(fontFeatures: AppTypography.tabularFigures),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          const DisabledFade(
            disabled: true,
            child: TrackCover(file: null, size: CoverSizes.listDesktop),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            flex: SongColumns.title,
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            flex: SongColumns.artist,
            child: Text(
              artist,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            flex: SongColumns.album,
            child: Text(
              l10n.music_fileMissing,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style,
            ),
          ),
          const SizedBox(width: SongColumns.like),
          SizedBox(
            width: SongColumns.duration,
            child: Text(
              formatDuration((seconds ?? 0) * 1000),
              textAlign: TextAlign.right,
              style: style.copyWith(fontFeatures: AppTypography.tabularFigures),
            ),
          ),
          SizedBox(width: SongColumns.more, child: removeButton),
        ],
      ),
    );
  }
}
