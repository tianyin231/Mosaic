import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/pressable.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/music/data/library_index.dart';
import 'package:mosaic/modules/music/ui/controllers/music_providers.dart';
import 'package:mosaic/modules/music/ui/music_routes.dart';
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

/// 文字行高（字号 × 行高倍数）
double _lineHeight(TextStyle s) => (s.fontSize ?? 14) * (s.height ?? 1.2);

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
        AppSpacing.sm + _lineHeight(titleStyle) + _lineHeight(subStyle);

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
              onPressed: () => context.push(albumLocation(a.id)),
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
        _lineHeight(nameStyle) +
        (mobile ? 0 : _lineHeight(subStyle));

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
              onPressed: () => context.push(artistLocation(a.id)),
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
