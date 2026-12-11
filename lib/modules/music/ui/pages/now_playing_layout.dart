import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/controls.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/motion.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/music/data/music_player.dart';
import 'package:mosaic/modules/music/ui/controllers/playlist_providers.dart';
import 'package:mosaic/modules/music/ui/widgets/lyrics_view.dart';
import 'package:mosaic/modules/music/ui/widgets/player_controls.dart';
import 'package:mosaic/modules/music/ui/widgets/playlist_actions.dart';
import 'package:mosaic/modules/music/ui/widgets/queue_view.dart';

/// 正在播放页的排法（docs/modules/music.md 第 3 节）：
/// - 宽（电脑、内容区 ≥ [NowPlayingSizes.twoColumnMinWidth]）：左边封面和控制，右边歌词
/// - 窄（手机、窄窗口）：封面和歌词二选一（「歌词」按钮切换，手机上也可以左右滑），控制在下面
class NowPlayingLayout extends StatelessWidget {
  const NowPlayingLayout({
    super.key,
    required this.player,
    required this.state,
    required this.cover,
    required this.wide,
    required this.mobile,
    required this.showLyrics,
    required this.onToggleLyrics,
    required this.onClose,
  });

  final MusicPlayer player;
  final PlayerState state;
  final Widget cover;
  final bool wide;
  final bool mobile;
  final bool showLyrics;
  final VoidCallback onToggleLyrics;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final lyrics = LyricsView(player: player, track: state.track!);
    final top = _TopButtons(
      mobile: mobile,
      onClose: onClose,
      lyricsOn: wide ? null : showLyrics,
      onToggleLyrics: onToggleLyrics,
    );
    final controls = _Controls(player: player, state: state);

    if (wide) {
      return Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          children: [
            top,
            Expanded(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      children: [
                        Expanded(child: _coverBox(cover)),
                        const SizedBox(height: AppSpacing.xl),
                        controls,
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xxl),
                  Expanded(child: lyrics),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final art = AnimatedSwitcher(
      duration: AppMotion.standard,
      child: showLyrics
          ? KeyedSubtree(key: const ValueKey('lyrics'), child: lyrics)
          : KeyedSubtree(key: const ValueKey('cover'), child: _coverBox(cover)),
    );
    return Padding(
      padding: mobile
          ? const EdgeInsets.fromLTRB(
              AppSpacing.xl,
              AppSpacing.sm,
              AppSpacing.xl,
              AppSpacing.xl,
            )
          : const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        children: [
          top,
          const SizedBox(height: AppSpacing.lg),
          Expanded(child: art),
          const SizedBox(height: AppSpacing.xl),
          controls,
        ],
      ),
    );
  }

  /// 封面最大 [NowPlayingSizes.coverMax]，在可用空间里居中
  Widget _coverBox(Widget cover) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(
        maxWidth: NowPlayingSizes.coverMax,
        maxHeight: NowPlayingSizes.coverMax,
      ),
      child: cover,
    ),
  );
}

class _TopButtons extends StatelessWidget {
  const _TopButtons({
    required this.onClose,
    required this.mobile,
    required this.lyricsOn,
    required this.onToggleLyrics,
  });

  final VoidCallback onClose;
  final bool mobile;

  /// null：歌词一直显示在右边，不要切换按钮
  final bool? lyricsOn;
  final VoidCallback onToggleLyrics;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final close = AppIconButton(
      icon: AppIcons.caretDown,
      tooltip: l10n.music_collapse,
      onPressed: onClose,
    );
    final lyrics = lyricsOn == null
        ? null
        : AppIconButton(
            icon: AppIcons.quotes,
            selectedIcon: AppIcons.quotesFill,
            selected: lyricsOn!,
            tooltip: l10n.music_lyrics,
            onPressed: onToggleLyrics,
          );
    final queue = AppIconButton(
      icon: AppIcons.queue,
      tooltip: l10n.music_queue,
      onPressed: () => unawaited(showQueue(context)),
    );
    const gap = SizedBox(width: AppSpacing.xs);
    return Row(
      children: mobile
          ? [close, const Spacer(), ?lyrics, gap, queue]
          : [const Spacer(), ?lyrics, gap, queue, gap, close],
    );
  }
}

/// 歌名、艺人、进度、按钮、音量（封面下面那一栏）
class _Controls extends StatelessWidget {
  const _Controls({required this.player, required this.state});

  final MusicPlayer player;
  final PlayerState state;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final track = state.track!;
    return ConstrainedBox(
      constraints: const BoxConstraints(
        maxWidth: NowPlayingSizes.controlsMaxWidth,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 歌名和艺人居中，右边是收藏（左边空出一样宽，免得歌名偏到一边）
          Row(
            children: [
              SizedBox(width: ControlSizes.of(t.formFactor).iconButton),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      track.title,
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: t.text.title,
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      track.artist ?? context.l10n.music_unknownArtist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.text.body.copyWith(
                        color: t.colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              _FavoriteButton(trackKey: track.trackKey),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          ProgressBar(player: player, duration: state.duration),
          const SizedBox(height: AppSpacing.sm),
          TransportControls(
            player: player,
            state: state,
            playSize: NowPlayingSizes.playButton,
          ),
          const SizedBox(height: AppSpacing.lg),
          VolumeControl(
            player: player,
            volume: state.volume,
            alignWithProgress: true,
          ),
        ],
      ),
    );
  }
}

/// 正在播放页的收藏按钮（P2-12）
class _FavoriteButton extends ConsumerWidget {
  const _FavoriteButton({required this.trackKey});

  final String trackKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final liked = ref.watch(
      favoriteKeysProvider.select((s) => s.contains(trackKey)),
    );
    return AppIconButton(
      icon: AppIcons.heart,
      selectedIcon: AppIcons.heartFill,
      selected: liked,
      tooltip: liked ? l10n.music_unfavorite : l10n.music_favorite,
      onPressed: () => unawaited(toggleFavorite(context, ref, trackKey)),
    );
  }
}
