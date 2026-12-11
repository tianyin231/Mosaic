import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/page_header.dart';
import 'package:mosaic/design/components/pressable.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/music/data/library_index.dart';
import 'package:mosaic/modules/music/ui/controllers/browse_providers.dart';
import 'package:mosaic/modules/music/ui/controllers/music_providers.dart';
import 'package:mosaic/modules/music/ui/music_routes.dart';
import 'package:mosaic/modules/music/ui/pages/browse_page.dart';
import 'package:mosaic/modules/music/ui/pages/music_page_frame.dart';
import 'package:mosaic/modules/music/ui/widgets/song_list.dart';
import 'package:mosaic/modules/music/ui/widgets/track_actions.dart';
import 'package:mosaic/modules/music/ui/widgets/track_cover.dart';

/// 专辑页 `/music/albums/:albumId`：大封面、专辑名、艺人、年份和时长；歌按碟号、曲号排，多碟时分组。
class AlbumPage extends ConsumerWidget {
  const AlbumPage({super.key, required this.albumId});

  final String albumId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final index = ref.watch(libraryIndexProvider).value;
    final album = index?.album(albumId);
    if (album == null) {
      return MusicPageFrame(
        header: AppPageHeader(title: l10n.music_kindAlbum),
        slivers: [if (index != null) MusicNotice(l10n.music_albumMissing)],
      );
    }
    final discs = album.discCount > 1;
    // 每首都是专辑艺人时不用每行再写一遍（合辑、有「feat.」的才写，UI-5）
    final showArtist = album.tracks.any((t) => t.row.artist != album.artist);
    return MusicPageFrame(
      header: _AlbumHeader(album: album),
      slivers: [
        if (!discs)
          SongListSliver(
            tracks: album.tracks,
            trackNumbers: true,
            showAlbum: false,
            showArtist: showArtist,
          )
        else
          for (final disc in {for (final t in album.tracks) t.row.discNo ?? 1})
            SliverMainAxisGroup(
              slivers: [
                SliverToBoxAdapter(child: _DiscLabel(disc)),
                SongListSliver(
                  tracks: [
                    for (final t in album.tracks)
                      if ((t.row.discNo ?? 1) == disc) t,
                  ],
                  trackNumbers: true,
                  showAlbum: false,
                  showArtist: showArtist,
                ),
              ],
            ),
      ],
    );
  }
}

class _DiscLabel extends StatelessWidget {
  const _DiscLabel(this.disc);

  final int disc;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg, bottom: AppSpacing.sm),
      child: Text(context.l10n.music_disc(disc), style: t.text.headline),
    );
  }
}

/// 详情页的头部（专辑页、艺人页共用）：电脑上封面在左、文字在右；手机上上下排、居中。
class DetailHeader extends StatelessWidget {
  const DetailHeader({
    super.key,
    required this.cover,
    required this.kind,
    required this.title,
    this.subtitle,
    this.onSubtitle,
    required this.meta,
    this.actions,
  });

  final Widget cover;

  /// 小字「专辑」「艺人」
  final String kind;
  final String title;
  final String? subtitle;
  final VoidCallback? onSubtitle;
  final String meta;

  /// 「播放」「随机播放」
  final Widget? actions;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final mobile = t.formFactor == FormFactor.mobile;
    final navigator = Navigator.of(context);
    final back = navigator.canPop()
        ? AppIconButton(
            icon: AppIcons.caretLeft,
            tooltip: context.l10n.common_back,
            onPressed: () => navigator.maybePop(),
          )
        : null;

    final sub = subtitle == null
        ? null
        : Pressable(
            onPressed: onSubtitle,
            pressScale: null,
            semanticLabel: subtitle,
            builder: (context, _) => Text(
              subtitle!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: mobile ? TextAlign.center : TextAlign.start,
              style: t.text.headline.copyWith(color: t.colors.accentInk),
            ),
          );
    final texts = <Widget>[
      Text(
        kind,
        style: t.text.caption.copyWith(
          fontWeight: FontWeight.w600,
          color: t.colors.textSecondary,
        ),
      ),
      const SizedBox(height: AppSpacing.xs),
      Text(
        title,
        textAlign: mobile ? TextAlign.center : TextAlign.start,
        style: mobile ? t.text.title : t.text.largeTitle,
      ),
      if (sub != null) ...[const SizedBox(height: AppSpacing.xxs), sub],
      const SizedBox(height: AppSpacing.xs),
      Text(
        meta,
        textAlign: mobile ? TextAlign.center : TextAlign.start,
        style: t.text.callout.copyWith(color: t.colors.textSecondary),
      ),
      if (actions != null) ...[const SizedBox(height: AppSpacing.lg), actions!],
    ];

    if (mobile) {
      return Column(
        children: [
          if (back != null) Align(alignment: Alignment.centerLeft, child: back),
          cover,
          const SizedBox(height: AppSpacing.lg),
          ...texts,
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ?back,
        const SizedBox(height: AppSpacing.md),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            cover,
            const SizedBox(width: AppSpacing.xl),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: texts,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _AlbumHeader extends ConsumerWidget {
  const _AlbumHeader({required this.album});

  final AlbumGroup album;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final l10n = context.l10n;
    final library = ref.watch(musicLibraryProvider);
    final mobile = t.formFactor == FormFactor.mobile;
    final size = mobile ? CoverSizes.detailMobile : CoverSizes.detailDesktop;
    final artist = album.artist;
    final artistId = artist == null
        ? null
        : LibraryIndex.idOf(artist.toLowerCase());
    final metaParts = [
      if (album.year != null) '${album.year}',
      l10n.music_metaSongs(album.tracks.length),
      totalDuration(context, album.durationMs),
    ];
    return DetailHeader(
      cover: TrackCover(
        file: album.coverFile == null
            ? null
            : library.coverFile(album.coverFile!),
        size: size,
        radius: t.radii.lg,
        shadow: true,
      ),
      kind: l10n.music_kindAlbum,
      title: album.title ?? l10n.music_unknownAlbum,
      subtitle: artist ?? l10n.music_unknownArtist,
      // 专辑艺人不一定有对应的「艺人」（按歌曲艺人归组的），有才能点
      onSubtitle:
          artistId != null &&
              ref.read(libraryIndexProvider).value?.artist(artistId) != null
          ? () => context.push(artistLocation(artistId))
          : null,
      meta: metaParts.join(' · '),
      actions: PlayAllButtons(tracks: album.tracks, playLabel: l10n.music_play),
    );
  }
}
