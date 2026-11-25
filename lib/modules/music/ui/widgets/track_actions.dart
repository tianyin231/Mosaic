import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/context_menu.dart';
import 'package:mosaic/design/components/toast.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/music/data/library_index.dart';
import 'package:mosaic/modules/music/ui/controllers/browse_providers.dart';
import 'package:mosaic/modules/music/ui/controllers/player_providers.dart';
import 'package:mosaic/modules/music/ui/controllers/playlist_providers.dart';
import 'package:mosaic/modules/music/ui/music_routes.dart';
import 'package:mosaic/modules/music/ui/widgets/playlist_actions.dart';

/// 点了列表里的第 [index] 首：用整个列表（排序和搜索之后的）作为队列，从这首开始放
void playFromList(WidgetRef ref, List<LibraryTrack> list, int index) =>
    unawaited(
      ref.read(musicPlayerProvider).playList([
        for (final t in list) t.row,
      ], start: index),
    );

/// 歌曲的右键菜单 / 「⋯」菜单（docs/modules/music.md 第 3 节）。
/// 收藏、加到歌单 P2-12 加（[onRemove] 不为空时多一项「从歌单中移除」）；
/// 「在文件夹中显示」以后加（见 PROGRESS 已知问题）
List<AppMenuEntry> trackMenuEntries(
  BuildContext context,
  WidgetRef ref, {
  required List<LibraryTrack> list,
  required int index,
  VoidCallback? onRemove,
}) {
  final l10n = context.l10n;
  final player = ref.read(musicPlayerProvider);
  final row = list[index].row;
  final libraryIndex = ref.read(libraryIndexProvider).value;
  final albumId = LibraryIndex.albumIdOf(row);
  final artistId = LibraryIndex.artistIdOf(row);
  final liked = ref.read(favoriteKeysProvider).contains(row.trackKey);
  return [
    AppMenuItem(
      label: l10n.music_play,
      icon: AppIcons.play,
      onSelected: () => playFromList(ref, list, index),
    ),
    AppMenuItem(
      label: l10n.music_playNext,
      icon: AppIcons.queue,
      onSelected: () {
        unawaited(player.playNext([row]));
        AppToast.show(context, l10n.music_addedNext, icon: AppIcons.queue);
      },
    ),
    AppMenuItem(
      label: l10n.music_addToQueue,
      icon: AppIcons.plus,
      onSelected: () {
        unawaited(player.addToQueue([row]));
        AppToast.show(context, l10n.music_addedToQueue, icon: AppIcons.plus);
      },
    ),
    const AppMenuDivider(),
    AppMenuItem(
      label: liked ? l10n.music_unfavorite : l10n.music_favorite,
      icon: liked ? AppIcons.heartFill : AppIcons.heart,
      onSelected: () =>
          unawaited(toggleFavorite(context, ref, row.trackKey, toast: true)),
    ),
    AppMenuItem(
      label: l10n.music_addToPlaylist,
      icon: AppIcons.listPlus,
      onSelected: () =>
          unawaited(showAddToPlaylist(context, ref, [row.trackKey])),
    ),
    if (onRemove != null)
      AppMenuItem(
        label: l10n.music_removeFromPlaylist,
        icon: AppIcons.minus,
        destructive: true,
        onSelected: onRemove,
      ),
    const AppMenuDivider(),
    AppMenuItem(
      label: l10n.music_goToAlbum,
      icon: AppIcons.vinylRecord,
      enabled: libraryIndex?.album(albumId) != null,
      onSelected: () => openMusicPage(context, albumLocation(albumId)),
    ),
    AppMenuItem(
      label: l10n.music_goToArtist,
      icon: AppIcons.microphoneStage,
      enabled: libraryIndex?.artist(artistId) != null,
      onSelected: () => openMusicPage(context, artistLocation(artistId)),
    ),
  ];
}

/// 「播放全部」「随机播放」两个按钮（歌曲视图、专辑页、艺人页的头部）。
class PlayAllButtons extends ConsumerWidget {
  const PlayAllButtons({super.key, required this.tracks, this.playLabel});

  final List<LibraryTrack> tracks;

  /// 第一个按钮的字，默认「播放全部」（专辑页用「播放」）
  final String? playLabel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final enabled = tracks.isNotEmpty;
    void play({required bool shuffle}) => unawaited(
      ref.read(musicPlayerProvider).playList([
        for (final t in tracks) t.row,
      ], shuffle: shuffle),
    );
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        AppButton(
          label: playLabel ?? l10n.music_playAll,
          icon: AppIcons.playFill,
          variant: AppButtonVariant.primary,
          onPressed: enabled ? () => play(shuffle: false) : null,
        ),
        AppButton(
          label: l10n.music_shufflePlay,
          icon: AppIcons.shuffle,
          onPressed: enabled ? () => play(shuffle: true) : null,
        ),
      ],
    );
  }
}
