import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/pressable.dart';
import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/components/toast.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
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

/// 播放条（P2-6 先放在音乐页面底部；P2-9 挪进外壳，在所有页面都能看到）。
///
/// - 电脑：毛玻璃条，左边封面和歌名，中间按钮和进度条，右边音量和队列
/// - 手机：Dock 上方的一小条（封面、歌名、播放、下一首，顶上一条细进度线），点一下展开正在播放页
/// - 电脑：点左边的封面和歌名打开正在播放页
///
/// 队列是空的（没放过歌）时不显示。放不了的时候在这里弹提示。
class MusicPlayerBar extends ConsumerStatefulWidget {
  const MusicPlayerBar({super.key});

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
    final t = context.tokens;
    final player = ref.watch(musicPlayerProvider);
    final library = ref.watch(musicLibraryProvider);
    final mobile = t.formFactor == FormFactor.mobile;
    final inset = mobile ? AppSpacing.sm : AppLayout.pageInset(t.formFactor);
    return PlayerStateBuilder(
      player: player,
      builder: (context, state) {
        final track = state.track;
        if (track == null) return const SizedBox.shrink();
        return Padding(
          padding: EdgeInsets.fromLTRB(
            inset,
            AppSpacing.xs,
            inset,
            mobile ? AppSpacing.sm : AppSpacing.lg,
          ),
          child: mobile
              ? _MobileBar(
                  player: player,
                  state: state,
                  library: library,
                  coverKey: _coverKey,
                )
              : _DesktopBar(player: player, state: state, library: library),
        );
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
    return GlassPanel(
      kind: GlassKind.bar,
      radius: context.tokens.radii.lg,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: PlayerBarSizes.desktopHeight - AppSpacing.xs * 2,
        ),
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
                  children: [
                    TransportControls(
                      player: player,
                      state: state,
                      playSize: PlayerBarSizes.playButton * 0.9,
                    ),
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

class _MobileBar extends StatelessWidget {
  const _MobileBar({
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
      builder: (context, _) => GlassPanel(
        kind: GlassKind.bar,
        radius: t.radii.lg,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 顶上的细进度线
            RepaintBoundary(
              child: ValueListenableBuilder<Duration>(
                valueListenable: player.position,
                builder: (context, p, _) => Align(
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: total > 0
                        ? (p.inMilliseconds / total).clamp(0.0, 1.0)
                        : 0,
                    child: Container(
                      height: AppSpacing.xxs,
                      color: t.colors.accent,
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.sm,
                AppSpacing.xs,
                AppSpacing.xs,
                AppSpacing.sm,
              ),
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
          ],
        ),
      ),
    );
  }
}
