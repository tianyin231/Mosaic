import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/pressable.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/music/data/library_index.dart';
import 'package:mosaic/modules/music/ui/controllers/browse_providers.dart';
import 'package:mosaic/modules/music/data/music_player.dart';
import 'package:mosaic/modules/music/ui/controllers/music_providers.dart';
import 'package:mosaic/modules/music/ui/controllers/player_providers.dart';
import 'package:mosaic/modules/music/ui/widgets/song_row.dart';

export 'package:mosaic/modules/music/ui/widgets/song_row.dart'
    show formatDuration;

/// 歌曲列表（sliver）：电脑上是多列表格（表头可以点着排序），手机上是两行的列表。
///
/// 只画看得见的行（固定行高），一万首也能流畅滚动。
class SongListSliver extends ConsumerWidget {
  const SongListSliver({
    super.key,
    required this.tracks,
    this.trackNumbers = false,
    this.sortable = false,
    this.showAlbum = true,
    this.showArtist = true,
  });

  final List<LibraryTrack> tracks;

  /// 第一列显示曲号（专辑页），否则显示序号。有的歌没有曲号时整张都用序号（UI-5）
  final bool trackNumbers;

  /// 表头可以点着排序（歌曲视图）
  final bool sortable;

  /// 显示专辑那一列 / 副标题里的专辑（专辑页里不用）
  final bool showAlbum;

  /// 显示艺人那一列 / 副标题里的艺人（专辑页里每首都是专辑艺人时不用，UI-5）
  final bool showArtist;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ownNumbers =
        trackNumbers && tracks.every((t) => t.row.trackNo != null);
    final t = context.tokens;
    final mobile = t.formFactor == FormFactor.mobile;
    final library = ref.watch(musicLibraryProvider);
    final cover = mobile ? CoverSizes.listMobile : CoverSizes.listDesktop;
    final row = mobile ? t.density.mobileListRow : t.density.desktopListRow;
    final extent = row > cover + AppSpacing.xs * 2
        ? row
        : cover + AppSpacing.xs * 2;

    final player = ref.watch(musicPlayerProvider);

    final list = SliverFixedExtentList(
      itemExtent: extent,
      delegate: SliverChildBuilderDelegate((context, i) {
        // 只有看得见的行在听播放状态（换歌、播放暂停时更新高亮和音量柱）
        return ValueListenableBuilder<PlayerState>(
          valueListenable: player.state,
          builder: (context, state, _) {
            final data = SongRowData(
              list: tracks,
              index: i,
              library: library,
              current: state.track?.path == tracks[i].row.path,
              playing: state.playing,
            );
            return mobile
                ? MobileSongRow(
                    data: data,
                    showAlbum: showAlbum,
                    showArtist: showArtist,
                  )
                : DesktopSongRow(
                    data: data,
                    number: ownNumbers ? tracks[i].row.trackNo : i + 1,
                    showAlbum: showAlbum,
                    showArtist: showArtist,
                  );
          },
        );
      }, childCount: tracks.length),
    );
    if (mobile) return list;
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: SongTableHeader(
            sortable: sortable,
            showAlbum: showAlbum,
            showArtist: showArtist,
          ),
        ),
        list,
      ],
    );
  }
}

/// 电脑歌曲表格的表头（[sortable] 时点了按这一列排序）
class SongTableHeader extends ConsumerWidget {
  const SongTableHeader({
    super.key,
    required this.sortable,
    required this.showAlbum,
    this.showArtist = true,
    this.handle = false,
  });

  final bool sortable;
  final bool showAlbum;
  final bool showArtist;

  /// 每行前面有拖动手柄（歌单页），表头也空出这一列
  final bool handle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final l10n = context.l10n;
    final sort = ref.watch(browseSortProvider);
    final ctl = ref.read(browseSortProvider.notifier);

    Widget col(String label, SongSort by, {bool end = false}) {
      final on = sortable && sort.songs == by;
      final style = t.text.caption.copyWith(
        fontWeight: FontWeight.w600,
        color: on ? t.colors.textPrimary : t.colors.textSecondary,
      );
      final text = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(label, style: style, overflow: TextOverflow.ellipsis),
          ),
          if (on) ...[
            const SizedBox(width: AppSpacing.xxs),
            Icon(
              sort.songsDesc ? AppIcons.caretDown : AppIcons.caretUp,
              size: AppIconSizes.list * 0.75,
              color: t.colors.textPrimary,
            ),
          ],
        ],
      );
      final aligned = Align(
        alignment: end ? Alignment.centerRight : Alignment.centerLeft,
        child: text,
      );
      if (!sortable) return aligned;
      return Pressable(
        onPressed: () => ctl.sortSongs(by),
        pressScale: null,
        semanticLabel: '${l10n.music_sort} $label',
        builder: (_, _) => aligned,
      );
    }

    return LayoutBuilder(
      builder: (context, box) => _build(
        context,
        col,
        SongColumns.compact(box.maxWidth - (handle ? SongColumns.handle : 0)),
      ),
    );
  }

  Widget _build(
    BuildContext context,
    Widget Function(String label, SongSort by, {bool end}) col,
    bool compact,
  ) {
    final t = context.tokens;
    final l10n = context.l10n;
    return Container(
      height: t.density.desktopListRow * 0.75,
      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: t.colors.separator)),
      ),
      child: Row(
        children: [
          if (handle) const SizedBox(width: SongColumns.handle),
          SizedBox(
            width: SongColumns.number,
            child: Text(
              l10n.music_columnNumber,
              textAlign: TextAlign.center,
              style: t.text.caption.copyWith(
                fontWeight: FontWeight.w600,
                color: t.colors.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md + CoverSizes.listDesktop),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            flex: SongColumns.title,
            child: col(l10n.music_sortTitle, SongSort.title),
          ),
          if (showArtist && !compact) ...[
            const SizedBox(width: AppSpacing.md),
            Expanded(
              flex: SongColumns.artist,
              child: col(l10n.music_sortArtist, SongSort.artist),
            ),
          ],
          if (showAlbum && !compact) ...[
            const SizedBox(width: AppSpacing.md),
            Expanded(
              flex: SongColumns.album,
              child: col(l10n.music_sortAlbum, SongSort.album),
            ),
          ],
          const SizedBox(width: SongColumns.like),
          SizedBox(
            width: SongColumns.duration,
            child: col(l10n.music_sortDuration, SongSort.duration, end: true),
          ),
          if (!compact) const SizedBox(width: SongColumns.more),
        ],
      ),
    );
  }
}
