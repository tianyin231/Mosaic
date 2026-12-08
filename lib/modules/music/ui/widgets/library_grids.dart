import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/pressable.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/color_math.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/music/data/library_index.dart';
import 'package:mosaic/modules/music/data/music_library.dart';
import 'package:mosaic/modules/music/ui/controllers/music_providers.dart';
import 'package:mosaic/modules/music/ui/controllers/playlist_providers.dart';
import 'package:mosaic/modules/music/ui/music_routes.dart';
import 'package:mosaic/modules/music/ui/widgets/playlist_actions.dart';
import 'package:mosaic/modules/music/ui/widgets/track_cover.dart';

/// 网格的列数和每格宽度：电脑上每格至少 [minWidth]，手机上固定 [mobileColumns] 列
({int columns, double itemWidth}) _layout(
  double width,
  double gap, {
  required bool mobile,
  required double minWidth,
  required int mobileColumns,
}) {
  final cols = mobile
      ? mobileColumns
      : ((width + gap) / (minWidth + gap)).floor().clamp(1, 12);
  return (columns: cols, itemWidth: (width - gap * (cols - 1)) / cols);
}

/// 一行文字实际有多高：量一行中英文混排的样子（中文用的是兜底字体，比「字号 × 行高倍数」高一点），
/// 跟着系统的字体缩放走。往上取整，免得格子差一像素放不下（UI-1）
double _lineHeight(BuildContext context, TextStyle s) {
  final painter = TextPainter(
    text: TextSpan(text: '国Ag', style: s),
    textDirection: TextDirection.ltr,
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();
  final h = painter.height.ceilToDouble();
  painter.dispose();
  return h;
}

/// 专辑网格（sliver）：封面 + 专辑名 + 艺人（或年份）。点了打开专辑页
class AlbumGridSliver extends ConsumerWidget {
  const AlbumGridSliver({
    super.key,
    required this.albums,
    this.subtitleYear = false,
  });

  final List<AlbumGroup> albums;

  /// 副标题显示年份（艺人页里，艺人都一样，显示年份更有用）
  final bool subtitleYear;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final l10n = context.l10n;
    final mobile = t.formFactor == FormFactor.mobile;
    final library = ref.watch(musicLibraryProvider);
    final gap = mobile ? AppSpacing.lg : AppSpacing.xl;
    final titleStyle = t.text.callout.copyWith(fontWeight: FontWeight.w600);
    final subStyle = t.text.caption.copyWith(color: t.colors.textSecondary);
    final textHeight =
        AppSpacing.sm +
        _lineHeight(context, titleStyle) +
        _lineHeight(context, subStyle);

    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final g = _layout(
          constraints.crossAxisExtent,
          gap,
          mobile: mobile,
          minWidth: CoverSizes.gridMinDesktop,
          mobileColumns: 2,
        );
        return SliverGrid(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: g.columns,
            crossAxisSpacing: gap,
            mainAxisSpacing: gap,
            mainAxisExtent: g.itemWidth + textHeight,
          ),
          delegate: SliverChildBuilderDelegate((context, i) {
            final a = albums[i];
            final title = a.title ?? l10n.music_unknownAlbum;
            final sub = subtitleYear
                ? (a.year?.toString() ?? '')
                : (a.artist ?? l10n.music_unknownArtist);
            return Pressable(
              onPressed: () => openMusicPage(context, albumLocation(a.id)),
              semanticLabel: title,
              builder: (context, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TrackCover(
                    file: a.coverFile == null
                        ? null
                        : library.coverFile(a.coverFile!),
                    size: g.itemWidth,
                    radius: t.radii.md,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: titleStyle,
                  ),
                  Text(
                    sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: subStyle,
                  ),
                ],
              ),
            );
          }, childCount: albums.length),
        );
      },
    );
  }
}

/// 艺人网格（sliver）：圆形头像（用第一张专辑的封面）+ 名字 + 几张专辑
class ArtistGridSliver extends ConsumerWidget {
  const ArtistGridSliver({super.key, required this.artists});

  final List<ArtistGroup> artists;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final l10n = context.l10n;
    final mobile = t.formFactor == FormFactor.mobile;
    final library = ref.watch(musicLibraryProvider);
    final gap = mobile ? AppSpacing.md : AppSpacing.xl;
    final avatar = mobile ? CoverSizes.artistMobile : CoverSizes.artistDesktop;
    final nameStyle = t.text.callout.copyWith(fontWeight: FontWeight.w600);
    final subStyle = t.text.caption.copyWith(color: t.colors.textSecondary);
    final height =
        avatar +
        AppSpacing.sm +
        _lineHeight(context, nameStyle) +
        (mobile ? 0 : _lineHeight(context, subStyle));

    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final g = _layout(
          constraints.crossAxisExtent,
          gap,
          mobile: mobile,
          minWidth: avatar,
          mobileColumns: 3,
        );
        final size = avatar < g.itemWidth ? avatar : g.itemWidth;
        return SliverGrid(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: g.columns,
            crossAxisSpacing: gap,
            mainAxisSpacing: gap,
            mainAxisExtent: height,
          ),
          delegate: SliverChildBuilderDelegate((context, i) {
            final a = artists[i];
            final name = a.name ?? l10n.music_unknownArtist;
            return Pressable(
              onPressed: () => openMusicPage(context, artistLocation(a.id)),
              semanticLabel: name,
              builder: (context, _) => Column(
                children: [
                  TrackCover(
                    file: a.coverFile == null
                        ? null
                        : library.coverFile(a.coverFile!),
                    size: size,
                    circle: true,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: nameStyle,
                  ),
                  if (!mobile)
                    Text(
                      l10n.music_metaAlbums(a.albums.length),
                      maxLines: 1,
                      style: subStyle,
                    ),
                ],
              ),
            );
          }, childCount: artists.length),
        );
      },
    );
  }
}

/// 歌单网格（sliver，P2-12）：「我喜欢」+ 自己建的歌单 + 最后一格「新建歌单」。
/// 和专辑网格一样大小；点了打开歌单页
class PlaylistGridSliver extends ConsumerWidget {
  const PlaylistGridSliver({
    super.key,
    required this.favorites,
    required this.playlists,
    this.showCreate = true,
  });

  /// 「我喜欢」（搜索时对不上就是 null）
  final ResolvedPlaylist? favorites;
  final List<ResolvedPlaylist> playlists;

  /// 最后一格「新建歌单」（搜索时不显示）
  final bool showCreate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final l10n = context.l10n;
    final mobile = t.formFactor == FormFactor.mobile;
    final library = ref.watch(musicLibraryProvider);
    final gap = mobile ? AppSpacing.lg : AppSpacing.xl;
    final titleStyle = t.text.callout.copyWith(fontWeight: FontWeight.w600);
    final subStyle = t.text.caption.copyWith(color: t.colors.textSecondary);
    final textHeight =
        AppSpacing.sm +
        _lineHeight(context, titleStyle) +
        _lineHeight(context, subStyle);
    final all = [?favorites, ...playlists];

    Widget tile({
      required Widget cover,
      required String title,
      required String sub,
      required VoidCallback onPressed,
    }) => Pressable(
      onPressed: onPressed,
      semanticLabel: title,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          cover,
          const SizedBox(height: AppSpacing.sm),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: titleStyle,
          ),
          Text(
            sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: subStyle,
          ),
        ],
      ),
    );

    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final g = _layout(
          constraints.crossAxisExtent,
          gap,
          mobile: mobile,
          minWidth: CoverSizes.gridMinDesktop,
          mobileColumns: 2,
        );
        return SliverGrid(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: g.columns,
            crossAxisSpacing: gap,
            mainAxisSpacing: gap,
            mainAxisExtent: g.itemWidth + textHeight,
          ),
          delegate: SliverChildBuilderDelegate((context, i) {
            if (i == all.length) {
              return tile(
                cover: _CreateCover(size: g.itemWidth),
                title: l10n.music_newPlaylist,
                sub: '',
                onPressed: () => unawaited(createPlaylist(context, ref)),
              );
            }
            final p = all[i];
            return tile(
              cover: PlaylistCover(
                playlist: p,
                library: library,
                size: g.itemWidth,
                radius: t.radii.md,
              ),
              title: p.isFavorites ? l10n.music_favorites : p.name ?? '',
              sub: l10n.music_metaSongs(p.items.length),
              onPressed: () => openMusicPage(context, playlistLocation(p.id)),
            );
          }, childCount: all.length + (showCreate ? 1 : 0)),
        );
      },
    );
  }
}

/// 歌单的封面：「我喜欢」是强调色渐变上一颗爱心；别的歌单用第一首有封面的歌的封面
class PlaylistCover extends StatelessWidget {
  const PlaylistCover({
    super.key,
    required this.playlist,
    required this.library,
    required this.size,
    required this.radius,
    this.shadow = false,
  });

  final ResolvedPlaylist playlist;
  final MusicLibrary library;
  final double size;
  final double radius;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = t.colors;
    if (!playlist.isFavorites) {
      final f = playlist.coverFile;
      return TrackCover(
        file: f == null ? null : library.coverFile(f),
        size: size,
        radius: radius,
        shadow: shadow,
      );
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: shadow ? t.shadows.floating : null,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            ColorMath.mix(c.accent, ColorMath.white, 0.3),
            c.accent,
            ColorMath.mix(c.accent, ColorMath.black, 0.25),
          ],
        ),
      ),
      alignment: Alignment.center,
      child: Icon(AppIcons.heartFill, size: size * 0.38, color: c.onAccent),
    );
  }
}

/// 「新建歌单」那一格的封面：浅灰底 + 加号
class _CreateCover extends StatelessWidget {
  const _CreateCover({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: t.colors.fill,
        borderRadius: BorderRadius.circular(t.radii.md),
      ),
      alignment: Alignment.center,
      child: Icon(
        AppIcons.plus,
        size: size * 0.2,
        color: t.colors.textSecondary,
      ),
    );
  }
}
