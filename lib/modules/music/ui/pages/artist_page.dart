import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/page_header.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/music/ui/controllers/browse_providers.dart';
import 'package:mosaic/modules/music/ui/controllers/music_providers.dart';
import 'package:mosaic/modules/music/ui/pages/album_page.dart';
import 'package:mosaic/modules/music/ui/pages/music_page_frame.dart';
import 'package:mosaic/modules/music/ui/widgets/library_grids.dart';
import 'package:mosaic/modules/music/ui/widgets/song_list.dart';
import 'package:mosaic/modules/music/ui/widgets/track_actions.dart';
import 'package:mosaic/modules/music/ui/widgets/track_cover.dart';

/// 艺人页 `/music/artists/:artistId`：头像、名字、几张专辑几首歌；专辑网格 + 全部歌曲。
class ArtistPage extends ConsumerWidget {
  const ArtistPage({super.key, required this.artistId});

  final String artistId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final l10n = context.l10n;
    final library = ref.watch(musicLibraryProvider);
    final index = ref.watch(libraryIndexProvider).value;
    final artist = index?.artist(artistId);
    if (artist == null) {
      return MusicPageFrame(
        header: AppPageHeader(title: l10n.music_kindArtist),
        slivers: [if (index != null) MusicNotice(l10n.music_artistMissing)],
      );
    }
    final mobile = t.formFactor == FormFactor.mobile;
    Widget section(String text) => SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.only(
          top: AppSpacing.xl,
          bottom: AppSpacing.md,
        ),
        child: Text(text, style: t.text.title),
      ),
    );
    return MusicPageFrame(
      header: DetailHeader(
        cover: TrackCover(
          file: artist.coverFile == null
              ? null
              : library.coverFile(artist.coverFile!),
          size: mobile ? CoverSizes.detailMobile : CoverSizes.detailDesktop,
          circle: true,
          shadow: true,
        ),
        kind: l10n.music_kindArtist,
        title: artist.name ?? l10n.music_unknownArtist,
        meta:
            '${l10n.music_metaAlbums(artist.albums.length)} · '
            '${l10n.music_metaSongs(artist.tracks.length)}',
        actions: PlayAllButtons(tracks: artist.tracks),
      ),
      slivers: [
        section(l10n.music_viewAlbums),
        AlbumGridSliver(albums: artist.albums, subtitleYear: true),
        section(l10n.music_viewSongs),
        SongListSliver(tracks: artist.tracks),
      ],
    );
  }
}
