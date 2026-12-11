import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/context_menu.dart';
import 'package:mosaic/design/components/list_tile.dart';
import 'package:mosaic/design/components/pressable.dart';
import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/controls.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/design/tokens/typography.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/music/data/library_index.dart';
import 'package:mosaic/modules/music/data/music_library.dart';
import 'package:mosaic/modules/music/ui/controllers/playlist_providers.dart';
import 'package:mosaic/modules/music/ui/widgets/level_meter.dart';
import 'package:mosaic/modules/music/ui/widgets/playlist_actions.dart';
import 'package:mosaic/modules/music/ui/widgets/track_actions.dart';
import 'package:mosaic/modules/music/ui/widgets/track_cover.dart';

/// 时长显示成「3:52」；读不出来时是「--:--」（[zero] 为 true 时是「0:00」，播放进度用）
String formatDuration(int ms, {bool zero = false}) {
  if (ms <= 0) return zero ? '0:00' : '--:--';
  final s = (ms / 1000).round();
  final h = s ~/ 3600;
  final m = (s % 3600) ~/ 60;
  final sec = (s % 60).toString().padLeft(2, '0');
  return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$sec' : '$m:$sec';
}

/// 电脑表格的列宽：（拖动手柄）、序号、封面、标题、艺人、专辑、收藏、时长、「⋯」
abstract final class SongColumns {
  static const double handle = 28;
  static const double number = 28;
  static const double like = 28;
  static const double duration = 52;
  static const double more = 28;
  static const int title = 20;
  static const int artist = 13;
  static const int album = 13;

  /// 一行（不算歌单的拖动手柄）比这窄时不分列：艺人、专辑写在歌名下面，
  /// 表头也只剩序号、标题、时长（电脑窗口拖得很窄时，UI-2）
  static bool compact(double rowWidth) =>
      rowWidth < AppLayout.compactContentWidth;
}

/// 列表里的第 [index] 首（列表本身就是点了之后的播放队列）
class SongRowData {
  const SongRowData({
    required this.list,
    required this.index,
    required this.library,
    required this.current,
    required this.playing,
    this.onRemove,
  });

  final List<LibraryTrack> list;
  final int index;
  final MusicLibrary library;

  /// 这首是不是正在放（或暂停在）的那首
  final bool current;
  final bool playing;

  /// 在歌单页里：菜单多一项「从歌单中移除」（P2-12）
  final VoidCallback? onRemove;

  LibraryTrack get track => list[index];
}

/// 在 [context] 这个控件的位置弹出歌曲菜单（右键时用鼠标的位置）
Future<void> showTrackMenu(
  BuildContext context,
  WidgetRef ref,
  SongRowData d, {
  Offset? at,
}) {
  Offset position = at ?? Offset.zero;
  if (at == null) {
    final box = context.findRenderObject()! as RenderBox;
    position = box.localToGlobal(box.size.bottomRight(Offset.zero));
  }
  return showAppMenu(
    context,
    position: position,
    entries: trackMenuEntries(
      context,
      ref,
      list: d.list,
      index: d.index,
      onRemove: d.onRemove,
    ),
  );
}

/// 电脑上的一行：双击播放；鼠标移上去时序号变成播放按钮、右边出现「⋯」；右键弹菜单。
class DesktopSongRow extends ConsumerWidget {
  const DesktopSongRow({
    super.key,
    required this.data,
    required this.number,
    required this.showAlbum,
    this.showArtist = true,
  });

  final SongRowData data;
  final int? number;
  final bool showAlbum;
  final bool showArtist;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final c = t.colors;
    final l10n = context.l10n;
    final r = data.track.row;
    final secondary = t.text.callout.copyWith(color: c.textSecondary);
    final artist = r.artist ?? l10n.music_unknownArtist;
    // 窄的时候写在歌名下面的那一行
    final details = [
      if (showArtist) artist,
      if (showAlbum) r.album ?? l10n.music_unknownAlbum,
    ].join(' · ');
    final title = Text(
      r.title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: t.text.callout.copyWith(
        fontWeight: FontWeight.w500,
        color: data.current ? c.accentInk : null,
      ),
    );
    void play() => playFromList(ref, data.list, data.index);
    return GestureDetector(
      onDoubleTap: play,
      onSecondaryTapUp: (d) =>
          unawaited(showTrackMenu(context, ref, data, at: d.globalPosition)),
      child: Pressable(
        // 单击只有悬停和按下的效果；双击才播放（和常见的电脑播放器一样）
        onPressed: () {},
        pressScale: null,
        semanticLabel: '${r.title}，${r.artist ?? l10n.music_unknownArtist}',
        builder: (context, states) {
          final hovered = states.contains(WidgetState.hovered);
          return AnimatedSurface(
            stateKey: (states.key, data.current),
            radius: t.radii.md,
            color: data.current
                ? c.accentSoft
                : hovered
                ? c.fill
                : const Color(0x00000000),
            child: LayoutBuilder(
              builder: (context, box) {
                final compact = SongColumns.compact(box.maxWidth);
                return Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: SongColumns.number,
                        child: Center(
                          child: hovered
                              ? AppIconButton(
                                  icon: AppIcons.playFill,
                                  tooltip: l10n.music_play,
                                  size: SongColumns.number,
                                  onPressed: play,
                                )
                              : data.current
                              ? LevelMeter(playing: data.playing)
                              : Text(
                                  number == null ? '' : '$number',
                                  style: secondary.copyWith(
                                    fontFeatures: AppTypography.tabularFigures,
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      TrackCover(
                        file: r.coverFile == null
                            ? null
                            : data.library.coverFile(r.coverFile!),
                        size: CoverSizes.listDesktop,
                      ),
                      const SizedBox(width: AppSpacing.md),
                      if (compact)
                        // 窄的时候没地方分列：艺人、专辑写在歌名下面
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              title,
                              if (details.isNotEmpty)
                                Text(
                                  details,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: t.text.caption.copyWith(
                                    fontWeight: FontWeight.w400,
                                    color: c.textSecondary,
                                  ),
                                ),
                            ],
                          ),
                        )
                      else ...[
                        Expanded(flex: SongColumns.title, child: title),
                        if (showArtist) ...[
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            flex: SongColumns.artist,
                            child: Text(
                              artist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: secondary,
                            ),
                          ),
                        ],
                      ],
                      if (showAlbum && !compact) ...[
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          flex: SongColumns.album,
                          child: Text(
                            r.album ?? l10n.music_unknownAlbum,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: secondary,
                          ),
                        ),
                      ],
                      SizedBox(
                        width: SongColumns.like,
                        child: _LikeButton(
                          trackKey: r.trackKey,
                          hovered: hovered,
                        ),
                      ),
                      SizedBox(
                        width: SongColumns.duration,
                        child: Text(
                          formatDuration(r.durationMs),
                          textAlign: TextAlign.right,
                          style: secondary.copyWith(
                            fontFeatures: AppTypography.tabularFigures,
                          ),
                        ),
                      ),
                      // 窄的时候省掉「⋯」这一列，菜单靠右键
                      if (!compact)
                        SizedBox(
                          width: SongColumns.more,
                          child: hovered
                              ? Builder(
                                  builder: (context) => AppIconButton(
                                    icon: AppIcons.dotsThree,
                                    tooltip: l10n.music_more,
                                    size: SongColumns.more,
                                    onPressed: () => unawaited(
                                      showTrackMenu(context, ref, data),
                                    ),
                                  ),
                                )
                              : null,
                        ),
                    ],
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

/// 手机上的一行：点一下播放；长按或点「⋯」弹菜单。正在放的那首高亮、右边有跳动的音量柱。
class MobileSongRow extends ConsumerWidget {
  const MobileSongRow({
    super.key,
    required this.data,
    required this.showAlbum,
    this.showArtist = true,
    this.longPressMenu = true,
  });

  final SongRowData data;
  final bool showAlbum;
  final bool showArtist;

  /// 长按弹菜单。歌单页里长按是拖动排序，菜单只能点「⋯」
  final bool longPressMenu;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final r = data.track.row;
    final artist = r.artist ?? l10n.music_unknownArtist;
    final liked = ref.watch(
      favoriteKeysProvider.select((s) => s.contains(r.trackKey)),
    );
    final details = [
      if (showArtist) artist,
      if (showAlbum) r.album ?? l10n.music_unknownAlbum,
    ].join(' · ');
    return AppListTile(
      title: r.title,
      subtitle: details.isEmpty ? null : details,
      selected: data.current,
      leading: TrackCover(
        file: r.coverFile == null ? null : data.library.coverFile(r.coverFile!),
        size: CoverSizes.listMobile,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (data.current) LevelMeter(playing: data.playing),
          if (liked)
            Semantics(
              label: l10n.music_favorited,
              child: Icon(
                AppIcons.heartFill,
                size: AppIconSizes.list * 0.75,
                color: context.tokens.colors.accentInk,
              ),
            ),
          Builder(
            builder: (context) => AppIconButton(
              icon: AppIcons.dotsThree,
              tooltip: l10n.music_more,
              size: ControlSizes.mobile.iconButton,
              onPressed: () => unawaited(showTrackMenu(context, ref, data)),
            ),
          ),
        ],
      ),
      onTap: () => playFromList(ref, data.list, data.index),
      onLongPress: longPressMenu
          ? () => unawaited(showTrackMenu(context, ref, data))
          : null,
    );
  }
}

/// 电脑表格里的收藏按钮：收藏了的一直显示实心爱心；没收藏的只在鼠标移上去时出现
class _LikeButton extends ConsumerWidget {
  const _LikeButton({required this.trackKey, required this.hovered});

  final String trackKey;
  final bool hovered;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final liked = ref.watch(
      favoriteKeysProvider.select((s) => s.contains(trackKey)),
    );
    if (!liked && !hovered) return const SizedBox.shrink();
    return AppIconButton(
      icon: AppIcons.heart,
      selectedIcon: AppIcons.heartFill,
      selected: liked,
      tooltip: liked ? l10n.music_unfavorite : l10n.music_favorite,
      size: SongColumns.like,
      iconSize: AppIconSizes.list * 0.85,
      onPressed: () => unawaited(toggleFavorite(context, ref, trackKey)),
    );
  }
}
