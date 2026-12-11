import 'dart:async';

import 'package:flutter/widgets.dart';

import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/slider.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/motion.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/design/tokens/typography.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/music/data/music_player.dart';
import 'package:mosaic/modules/music/domain/play_queue.dart';
import 'package:mosaic/modules/music/ui/widgets/song_row.dart';

/// 跟着播放状态重建（换歌、播放暂停、随机循环、音量）。进度不在这里，见 [ProgressBar]
class PlayerStateBuilder extends StatelessWidget {
  const PlayerStateBuilder({
    super.key,
    required this.player,
    required this.builder,
  });

  final MusicPlayer player;
  final Widget Function(BuildContext context, PlayerState state) builder;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<PlayerState>(
    valueListenable: player.state,
    builder: (context, state, _) => builder(context, state),
  );
}

/// 随机、上一首、播放 / 暂停、下一首、循环。[compact] 时不要随机和循环（手机播放条）
class TransportControls extends StatelessWidget {
  const TransportControls({
    super.key,
    required this.player,
    required this.state,
    this.compact = false,
    this.buttonSize,
    this.playSize = PlayerBarSizes.playButton,
  });

  final MusicPlayer player;
  final PlayerState state;
  final bool compact;
  final double? buttonSize;
  final double playSize;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final repeatLabel = switch (state.repeat) {
      LoopMode.off => l10n.music_repeatOff,
      LoopMode.all => l10n.music_repeatAll,
      LoopMode.one => l10n.music_repeatOne,
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!compact) ...[
          AppIconButton(
            icon: AppIcons.shuffle,
            tooltip: l10n.music_shuffle,
            selected: state.shuffle,
            size: buttonSize,
            onPressed: () => unawaited(player.setShuffle(!state.shuffle)),
          ),
          const SizedBox(width: AppSpacing.xs),
          AppIconButton(
            icon: AppIcons.skipBackFill,
            tooltip: l10n.music_previous,
            size: buttonSize,
            onPressed: () => unawaited(player.previous()),
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
        PlayPauseButton(player: player, playing: state.playing, size: playSize),
        const SizedBox(width: AppSpacing.xs),
        AppIconButton(
          icon: AppIcons.skipForwardFill,
          tooltip: l10n.music_next,
          size: buttonSize,
          onPressed: state.hasNext ? () => unawaited(player.next()) : null,
        ),
        if (!compact) ...[
          const SizedBox(width: AppSpacing.xs),
          AppIconButton(
            icon: state.repeat == LoopMode.one
                ? AppIcons.repeatOnce
                : AppIcons.repeat,
            tooltip: repeatLabel,
            selected: state.repeat != LoopMode.off,
            size: buttonSize,
            onPressed: () => unawaited(player.cycleRepeat()),
          ),
        ],
      ],
    );
  }
}

/// 播放 / 暂停：图标交叉淡化（docs/modules/music.md 第 3 节「动效」）
class PlayPauseButton extends StatelessWidget {
  const PlayPauseButton({
    super.key,
    required this.player,
    required this.playing,
    this.size = PlayerBarSizes.playButton,
  });

  final MusicPlayer player;
  final bool playing;
  final double size;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AnimatedSwitcher(
      duration: AppMotion.micro,
      child: AppIconButton(
        key: ValueKey(playing),
        icon: playing ? AppIcons.pauseFill : AppIcons.playFill,
        tooltip: playing ? l10n.music_pause : l10n.music_play,
        size: size,
        iconSize: size * 0.6,
        onPressed: () => unawaited(player.togglePlay()),
      ),
    );
  }
}

/// 进度条 + 两头的时间。拖动时只改显示，松手才跳过去（不然一路都在跳）
class ProgressBar extends StatefulWidget {
  const ProgressBar({super.key, required this.player, required this.duration});

  final MusicPlayer player;
  final Duration duration;

  @override
  State<ProgressBar> createState() => _ProgressBarState();
}

class _ProgressBarState extends State<ProgressBar> {
  /// 正在拖动时的位置（毫秒）
  double? _dragging;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final l10n = context.l10n;
    final total = widget.duration.inMilliseconds.toDouble();
    final time = t.text.caption.copyWith(
      color: t.colors.textSecondary,
      fontFeatures: AppTypography.tabularFigures,
    );
    return RepaintBoundary(
      child: ValueListenableBuilder<Duration>(
        valueListenable: widget.player.position,
        builder: (context, position, _) {
          final ms =
              _dragging ?? position.inMilliseconds.clamp(0, total).toDouble();
          return Row(
            children: [
              SizedBox(
                width: PlayerBarSizes.timeWidth,
                child: Text(
                  formatDuration(ms.round(), zero: true),
                  textAlign: TextAlign.right,
                  style: time,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: AppSlider(
                  value: total > 0 ? ms : 0,
                  max: total > 0 ? total : 1,
                  semanticLabel: l10n.music_progress,
                  semanticValue: (v) => formatDuration(v.round(), zero: true),
                  onChanged: total > 0
                      ? (v) => setState(() => _dragging = v)
                      : null,
                  onChangeEnd: (v) {
                    setState(() => _dragging = null);
                    unawaited(
                      widget.player.seek(Duration(milliseconds: v.round())),
                    );
                  },
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              SizedBox(
                width: PlayerBarSizes.timeWidth,
                child: Text(formatDuration(total.round()), style: time),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// 音量：喇叭图标 + 滑块。拖动时实时变，松手时记下来
class VolumeControl extends StatelessWidget {
  const VolumeControl({
    super.key,
    required this.player,
    required this.volume,
    this.width = PlayerBarSizes.volumeWidth,
    this.alignWithProgress = false,
  });

  final MusicPlayer player;
  final double volume;

  /// 滑块的宽度；null 时铺满
  final double? width;

  /// 放在 [ProgressBar] 下面（正在播放页）：滑块和进度条左右对齐，喇叭在左边时间那一格里（UI-5）
  final bool alignWithProgress;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final l10n = context.l10n;
    final slider = AppSlider(
      value: volume,
      semanticLabel: l10n.music_volume,
      semanticValue: (v) => '${(v * 100).round()}%',
      onChanged: (v) => unawaited(player.setVolume(v, save: false)),
      onChangeEnd: (v) => unawaited(player.setVolume(v)),
    );
    final icon = Icon(
      volume == 0 ? AppIcons.speakerX : AppIcons.speakerHigh,
      size: AppIconSizes.list,
      color: t.colors.textSecondary,
    );
    if (alignWithProgress) {
      return Row(
        children: [
          SizedBox(
            width: PlayerBarSizes.timeWidth,
            child: Align(alignment: Alignment.centerRight, child: icon),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: slider),
          const SizedBox(width: AppSpacing.sm + PlayerBarSizes.timeWidth),
        ],
      );
    }
    return Row(
      mainAxisSize: width == null ? MainAxisSize.max : MainAxisSize.min,
      children: [
        icon,
        const SizedBox(width: AppSpacing.sm),
        if (width == null)
          Expanded(child: slider)
        else
          SizedBox(width: width, child: slider),
      ],
    );
  }
}

/// 细进度线（不能拖）：手机播放条下边、首页小组件里用
class ProgressLine extends StatelessWidget {
  const ProgressLine({super.key, required this.player, required this.duration});

  final MusicPlayer player;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final c = context.tokens.colors;
    final total = duration.inMilliseconds;
    return SizedBox(
      height: AppSpacing.xxs,
      child: ColoredBox(
        color: c.separator,
        child: RepaintBoundary(
          child: ValueListenableBuilder<Duration>(
            valueListenable: player.position,
            builder: (context, p, _) => FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: total > 0
                  ? (p.inMilliseconds / total).clamp(0.0, 1.0)
                  : 0,
              child: ColoredBox(color: c.accent),
            ),
          ),
        ),
      ),
    );
  }
}
