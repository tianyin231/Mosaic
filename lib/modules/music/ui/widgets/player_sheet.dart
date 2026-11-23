import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/music/ui/controllers/music_providers.dart';
import 'package:mosaic/modules/music/ui/controllers/player_providers.dart';
import 'package:mosaic/modules/music/ui/widgets/player_controls.dart';
import 'package:mosaic/modules/music/ui/widgets/queue_view.dart';
import 'package:mosaic/modules/music/ui/widgets/track_cover.dart';

/// 手机上的播放控制面板（Sheet）：大封面、进度、全部按钮、音量、队列。
/// P2-7 做好正在播放页后换成它
class PlayerSheet extends ConsumerWidget {
  const PlayerSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final player = ref.watch(musicPlayerProvider);
    final library = ref.watch(musicLibraryProvider);
    return PlayerStateBuilder(
      player: player,
      builder: (context, state) {
        final track = state.track;
        if (track == null) return const SizedBox.shrink();
        return SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TrackCover(
                file: track.coverFile == null
                    ? null
                    : library.coverFile(track.coverFile!),
                size: CoverSizes.playerSheet,
                radius: t.radii.lg,
                shadow: true,
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                track.title,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: t.text.title,
              ),
              Text(
                track.artist ?? context.l10n.music_unknownArtist,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.text.body.copyWith(color: t.colors.textSecondary),
              ),
              const SizedBox(height: AppSpacing.md),
              ProgressBar(player: player, duration: state.duration),
              const SizedBox(height: AppSpacing.sm),
              TransportControls(
                player: player,
                state: state,
                playSize: PlayerBarSizes.playButton * 1.6,
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: VolumeControl(
                      player: player,
                      volume: state.volume,
                      width: null,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  AppIconButton(
                    icon: AppIcons.queue,
                    tooltip: context.l10n.music_queue,
                    onPressed: () => unawaited(showQueue(context)),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
