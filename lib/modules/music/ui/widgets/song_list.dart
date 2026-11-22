import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/list_tile.dart';
import 'package:mosaic/design/components/pressable.dart';
import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/design/tokens/typography.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/music/data/library_index.dart';
import 'package:mosaic/modules/music/data/music_library.dart';
import 'package:mosaic/modules/music/ui/controllers/browse_providers.dart';
import 'package:mosaic/modules/music/ui/controllers/music_providers.dart';
import 'package:mosaic/modules/music/ui/widgets/track_cover.dart';

/// 时长显示成「3:52」；读不出来时是「--:--」
String formatDuration(int ms) {
  if (ms <= 0) return '--:--';
  final s = (ms / 1000).round();
  final h = s ~/ 3600;
  final m = (s % 3600) ~/ 60;
  final sec = (s % 60).toString().padLeft(2, '0');
  return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$sec' : '$m:$sec';
}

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
  });

  final List<LibraryTrack> tracks;

  /// 第一列显示曲号（专辑页），否则显示序号
  final bool trackNumbers;

  /// 表头可以点着排序（歌曲视图）
  final bool sortable;

  /// 显示专辑那一列 / 副标题里的专辑（专辑页里不用）
  final bool showAlbum;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final mobile = t.formFactor == FormFactor.mobile;
    final library = ref.watch(musicLibraryProvider);
    final cover = mobile ? CoverSizes.listMobile : CoverSizes.listDesktop;
    final row = mobile ? t.density.mobileListRow : t.density.desktopListRow;
    final extent = row > cover + AppSpacing.xs * 2
        ? row
        : cover + AppSpacing.xs * 2;

    final list = SliverFixedExtentList(
      itemExtent: extent,
      delegate: SliverChildBuilderDelegate((context, i) {
        final track = tracks[i];
        final number = trackNumbers ? track.row.trackNo : i + 1;
        return mobile
            ? _MobileSongRow(
                track: track,
                library: library,
                showAlbum: showAlbum,
              )
            : _DesktopSongRow(
                track: track,
                library: library,
                number: number,
                showAlbum: showAlbum,
              );
      }, childCount: tracks.length),
    );
    if (mobile) return list;
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: _DesktopHeader(sortable: sortable, showAlbum: showAlbum),
        ),
        list,
      ],
    );
  }
}

/// 电脑表格的列宽：序号、封面、标题、艺人、专辑、时长
abstract final class _Cols {
  static const double number = 28;
  static const double duration = 52;
  static const int title = 20;
  static const int artist = 13;
  static const int album = 13;
}

class _DesktopHeader extends ConsumerWidget {
  const _DesktopHeader({required this.sortable, required this.showAlbum});

  final bool sortable;
  final bool showAlbum;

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

    return Container(
      height: t.density.desktopListRow * 0.75,
      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: t.colors.separator)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: _Cols.number,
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
            flex: _Cols.title,
            child: col(l10n.music_sortTitle, SongSort.title),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            flex: _Cols.artist,
            child: col(l10n.music_sortArtist, SongSort.artist),
          ),
          if (showAlbum) ...[
            const SizedBox(width: AppSpacing.md),
            Expanded(
              flex: _Cols.album,
              child: col(l10n.music_sortAlbum, SongSort.album),
            ),
          ],
          const SizedBox(width: AppSpacing.md),
          SizedBox(
            width: _Cols.duration,
            child: col(l10n.music_sortDuration, SongSort.duration, end: true),
          ),
        ],
      ),
    );
  }
}

class _DesktopSongRow extends StatelessWidget {
  const _DesktopSongRow({
    required this.track,
    required this.library,
    required this.number,
    required this.showAlbum,
  });

  final LibraryTrack track;
  final MusicLibrary library;
  final int? number;
  final bool showAlbum;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = t.colors;
    final l10n = context.l10n;
    final r = track.row;
    final secondary = t.text.callout.copyWith(color: c.textSecondary);
    // P2-6 接上播放（双击播放、右键菜单）；现在只有悬停效果
    return Pressable(
      onPressed: () {},
      pressScale: null,
      semanticLabel: '${r.title}，${r.artist ?? l10n.music_unknownArtist}',
      builder: (context, states) => AnimatedSurface(
        stateKey: states.key,
        radius: t.radii.md,
        color: states.contains(WidgetState.hovered)
            ? c.fill
            : const Color(0x00000000),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Row(
            children: [
              SizedBox(
                width: _Cols.number,
                child: Text(
                  number == null ? '' : '$number',
                  textAlign: TextAlign.center,
                  style: secondary.copyWith(
                    fontFeatures: AppTypography.tabularFigures,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              TrackCover(
                file: r.coverFile == null
                    ? null
                    : library.coverFile(r.coverFile!),
                size: CoverSizes.listDesktop,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                flex: _Cols.title,
                child: Text(
                  r.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.text.callout.copyWith(fontWeight: FontWeight.w500),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                flex: _Cols.artist,
                child: Text(
                  r.artist ?? l10n.music_unknownArtist,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: secondary,
                ),
              ),
              if (showAlbum) ...[
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  flex: _Cols.album,
                  child: Text(
                    r.album ?? l10n.music_unknownAlbum,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: secondary,
                  ),
                ),
              ],
              const SizedBox(width: AppSpacing.md),
              SizedBox(
                width: _Cols.duration,
                child: Text(
                  formatDuration(r.durationMs),
                  textAlign: TextAlign.right,
                  style: secondary.copyWith(
                    fontFeatures: AppTypography.tabularFigures,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MobileSongRow extends StatelessWidget {
  const _MobileSongRow({
    required this.track,
    required this.library,
    required this.showAlbum,
  });

  final LibraryTrack track;
  final MusicLibrary library;
  final bool showAlbum;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final r = track.row;
    final artist = r.artist ?? l10n.music_unknownArtist;
    return AppListTile(
      title: r.title,
      subtitle: showAlbum
          ? '$artist · ${r.album ?? l10n.music_unknownAlbum}'
          : artist,
      leading: TrackCover(
        file: r.coverFile == null ? null : library.coverFile(r.coverFile!),
        size: CoverSizes.listMobile,
      ),
      // P2-6 接上播放
      onTap: () {},
    );
  }
}
