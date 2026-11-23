import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/module/shell_accessory.dart';
import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/pressable.dart';
import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/components/toast.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/controls.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/music/data/library_database.dart';
import 'package:mosaic/modules/music/data/music_library.dart';
import 'package:mosaic/modules/music/data/music_player.dart';
import 'package:mosaic/modules/music/ui/controllers/music_providers.dart';
import 'package:mosaic/modules/music/ui/controllers/player_providers.dart';
import 'package:mosaic/modules/music/ui/widgets/player_controls.dart';
import 'package:mosaic/modules/music/ui/pages/now_playing_route.dart';
import 'package:mosaic/modules/music/ui/widgets/queue_view.dart';
import 'package:mosaic/modules/music/ui/widgets/track_cover.dart';

/// 迷你播放条：音乐模块的外壳挂件（P2-9），在所有页面都能看到。
///
/// - [ShellAccessorySlot.desktopBar]：毛玻璃条，左边封面和歌名（点了打开正在播放页），
///   中间按钮和进度条，右边音量和队列
/// - [ShellAccessorySlot.dockRow]：和 Dock 合在一起的那一行（封面、歌名、播放、下一首，
///   下边一条细进度线兼做和导航之间的分隔线），点一下展开正在播放页
///
/// 队列是空的（没放过歌）时外壳不显示它。放不了的时候在这里弹提示。
class MusicPlayerBar extends ConsumerStatefulWidget {
  const MusicPlayerBar({super.key, required this.slot});

  final ShellAccessorySlot slot;

  @override
  ConsumerState<MusicPlayerBar> createState() => _MusicPlayerBarState();
}

class _MusicPlayerBarState extends ConsumerState<MusicPlayerBar> {
  StreamSubscription<PlaybackProblem>? _problems;

  /// 手机上小封面的位置：正在播放页的大封面从这里飞出来
  final _coverKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _problems = ref.read(musicPlayerProvider).problems.listen(_onProblem);
  }

  @override
  void dispose() {
    unawaited(_problems?.cancel());
    super.dispose();
  }

  void _onProblem(PlaybackProblem p) {
    if (!mounted) return;
    final l10n = context.l10n;
    AppToast.show(context, switch (p.kind) {
      PlaybackProblemKind.engine => l10n.music_engineFailed,
      PlaybackProblemKind.file => l10n.music_cannotPlay(p.track!.title),
    }, icon: AppIcons.warningCircle);
  }

  @override
  Widget build(BuildContext context) {
    final player = ref.watch(musicPlayerProvider);
    final library = ref.watch(musicLibraryProvider);
    return PlayerStateBuilder(
      player: player,
      builder: (context, state) {
        if (state.track == null) return const SizedBox.shrink();
        return switch (widget.slot) {
          ShellAccessorySlot.desktopBar => _DesktopBar(
            player: player,
            state: state,
            library: library,
          ),
          ShellAccessorySlot.dockRow => _DockRow(
            player: player,
            state: state,
            library: library,
            coverKey: _coverKey,
          ),
        };
      },
    );
  }
}

class _TrackTitle extends StatelessWidget {
  const _TrackTitle({required this.track});

  final TrackRow track;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          track.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: t.text.callout.copyWith(fontWeight: FontWeight.w600),
        ),
        Text(
          track.artist ?? context.l10n.music_unknownArtist,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: t.text.caption.copyWith(color: t.colors.textSecondary),
        ),
      ],
    );
  }
}

Widget _cover(MusicLibrary library, TrackRow track, double size) => TrackCover(
  file: track.coverFile == null ? null : library.coverFile(track.coverFile!),
  size: size,
);

class _DesktopBar extends StatelessWidget {
  const _DesktopBar({
    required this.player,
    required this.state,
    required this.library,
  });

  final MusicPlayer player;
  final PlayerState state;
  final MusicLibrary library;

  @override
  Widget build(BuildContext context) {
    final track = state.track!;
    final mobile = context.tokens.formFactor == FormFactor.mobile;
    return GlassPanel(
      kind: GlassKind.bar,
      radius: context.tokens.radii.lg,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: SizedBox.expand(
        child: Row(
          children: [
            Expanded(
              child: Pressable(
                onPressed: () => unawaited(openNowPlaying(context)),
                pressScale: null,
                semanticLabel: context.l10n.music_openPlayer,
                builder: (context, _) => Row(
                  children: [
                    _cover(library, track, CoverSizes.playerBar),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(child: _TrackTitle(track: track)),
                  ],
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.lg),
            Flexible(
              flex: 2,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: PlayerBarSizes.controlsMaxWidth,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    TransportControls(
                      player: player,
                      state: state,
                      playSize: ControlSizes.desktop.buttonHeight,
                    ),
                    // 平板（手机档的控件更高）放不下进度条：只留按钮，进度在正在播放页里看
                    if (!mobile)
                      ProgressBar(player: player, duration: state.duration),
                  ],
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Flexible(
                    child: VolumeControl(player: player, volume: state.volume),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  AppIconButton(
                    icon: AppIcons.queue,
                    tooltip: context.l10n.music_queue,
                    onPressed: () => unawaited(showQueue(context)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DockRow extends StatelessWidget {
  const _DockRow({
    required this.player,
    required this.state,
    required this.library,
    required this.coverKey,
  });

  final MusicPlayer player;
  final PlayerState state;
  final MusicLibrary library;
  final GlobalKey coverKey;

  void _open(BuildContext context) {
    final box = coverKey.currentContext?.findRenderObject() as RenderBox?;
    final rect = box == null || !box.hasSize
        ? null
        : box.localToGlobal(Offset.zero) & box.size;
    unawaited(openNowPlaying(context, coverRect: rect));
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final track = state.track!;
    final total = state.duration.inMilliseconds;
    return Pressable(
      onPressed: () => _open(context),
      pressScale: null,
      semanticLabel: context.l10n.music_openPlayer,
      builder: (context, _) => Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(left: AppSpacing.xs),
              child: Row(
                children: [
                  KeyedSubtree(
                    key: coverKey,
                    child: _cover(library, track, CoverSizes.playerBar),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(child: _TrackTitle(track: track)),
                  TransportControls(
                    player: player,
                    state: state,
                    compact: true,
                  ),
                ],
              ),
            ),
          ),
          // 下边的细进度线，兼做和导航之间的分隔线
          SizedBox(
            height: AppSpacing.xxs,
            child: ColoredBox(
              color: t.colors.separator,
              child: RepaintBoundary(
                child: ValueListenableBuilder<Duration>(
                  valueListenable: player.position,
                  builder: (context, p, _) => FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: total > 0
                        ? (p.inMilliseconds / total).clamp(0.0, 1.0)
                        : 0,
                    child: ColoredBox(color: t.colors.accent),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
