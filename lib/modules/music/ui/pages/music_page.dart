import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/empty_state.dart';
import 'package:mosaic/design/components/list_tile.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/design/tokens/typography.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/music/data/library_database.dart';
import 'package:mosaic/modules/music/data/music_library.dart';
import 'package:mosaic/modules/music/ui/controllers/music_providers.dart';
import 'package:mosaic/modules/music/ui/widgets/add_music_folder.dart';
import 'package:mosaic/modules/music/ui/widgets/scan_status_banner.dart';

/// 音乐首页（P2-4 的临时版本）：空曲库时引导添加文件夹；有歌时显示扫描进度和全部歌曲。
///
/// P2-5 会换成五种视图（歌曲 / 专辑 / 艺人 / 文件夹 / 歌单），见 docs/modules/music.md 和原型。
class MusicPage extends ConsumerWidget {
  const MusicPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final folders = ref.watch(musicSettingsProvider.select((s) => s.folders));
    if (folders.isEmpty) {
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
    return const _Library();
  }
}

class _Library extends ConsumerWidget {
  const _Library();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final l10n = context.l10n;
    final library = ref.watch(musicLibraryProvider);
    final tracks = ref.watch(allTracksProvider).value ?? const <TrackRow>[];
    final inset = AppLayout.pageInset(t.formFactor);
    final mobile = t.formFactor == FormFactor.mobile;
    final dock =
        AppLayout.navStyleFor(MediaQuery.sizeOf(context).width) ==
        NavStyle.dock;
    final cover = mobile ? CoverSizes.listMobile : CoverSizes.listDesktop;
    final rowMin = mobile ? t.density.mobileListRow : t.density.desktopListRow;
    final extent = rowMin > cover + AppSpacing.xs * 2
        ? rowMin
        : cover + AppSpacing.xs * 2;

    return SafeArea(
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(inset, inset, inset, AppSpacing.md),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 侧栏布局里工具栏已经显示了「音乐」，大标题只在手机布局下显示
                  if (dock) Text(l10n.music_title, style: t.text.largeTitle),
                  Text(
                    l10n.music_trackCount(tracks.length),
                    style: t.text.callout.copyWith(
                      color: t.colors.textSecondary,
                    ),
                  ),
                  ValueListenableBuilder<LibraryStatus>(
                    valueListenable: library.status,
                    builder: (context, status, _) =>
                        ScanStatusBanner(status: status),
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              inset - (mobile ? AppSpacing.lg : AppSpacing.md),
              0,
              inset - (mobile ? AppSpacing.lg : AppSpacing.md),
              AppSpacing.xxl,
            ),
            sliver: SliverFixedExtentList(
              itemExtent: extent,
              delegate: SliverChildBuilderDelegate(
                (context, i) => _TrackTile(
                  track: tracks[i],
                  coverSize: cover,
                  library: library,
                ),
                childCount: tracks.length,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TrackTile extends StatelessWidget {
  const _TrackTile({
    required this.track,
    required this.coverSize,
    required this.library,
  });

  final TrackRow track;
  final double coverSize;
  final MusicLibrary library;

  static String _duration(int ms) {
    if (ms <= 0) return '--:--';
    final s = (ms / 1000).round();
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final l10n = context.l10n;
    final artist = track.artist ?? l10n.music_unknownArtist;
    final album = track.album ?? l10n.music_unknownAlbum;
    return AppListTile(
      title: track.title,
      subtitle: '$artist · $album',
      leading: TrackCover(
        file: track.coverFile == null
            ? null
            : library.coverFile(track.coverFile!),
        size: coverSize,
      ),
      trailing: Text(
        _duration(track.durationMs),
        style: t.text.callout.copyWith(
          color: t.colors.textSecondary,
          fontFeatures: AppTypography.tabularFigures,
        ),
      ),
    );
  }
}

/// 小封面：按显示尺寸解码（不按原图大小），没有封面或读不出来时显示音符。
class TrackCover extends StatelessWidget {
  const TrackCover({super.key, required this.file, required this.size});

  final File? file;
  final double size;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final placeholder = Container(
      width: size,
      height: size,
      color: t.colors.fill,
      alignment: Alignment.center,
      child: Icon(
        AppIcons.musicNotes,
        size: size / 2,
        color: t.colors.textTertiary,
      ),
    );
    final f = file;
    final px = (size * MediaQuery.devicePixelRatioOf(context)).round();
    return ClipRRect(
      borderRadius: BorderRadius.circular(t.radii.xs),
      child: f == null
          ? placeholder
          : Image.file(
              f,
              width: size,
              height: size,
              cacheWidth: px,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => placeholder,
            ),
    );
  }
}
