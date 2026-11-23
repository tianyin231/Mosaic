import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/motion.dart';
import 'package:mosaic/modules/music/data/library_database.dart';
import 'package:mosaic/modules/music/data/music_library.dart';
import 'package:mosaic/modules/music/ui/controllers/cover_palette_provider.dart';
import 'package:mosaic/modules/music/ui/controllers/music_providers.dart';
import 'package:mosaic/modules/music/ui/controllers/player_providers.dart';
import 'package:mosaic/modules/music/ui/pages/now_playing_layout.dart';
import 'package:mosaic/modules/music/ui/pages/now_playing_route.dart';
import 'package:mosaic/modules/music/ui/widgets/now_playing_background.dart';
import 'package:mosaic/modules/music/ui/widgets/player_controls.dart';
import 'package:mosaic/modules/music/ui/widgets/track_cover.dart';

/// 正在播放页（P2-7）：大封面，背景用封面的颜色；歌名、进度、按钮、音量。
/// 不管浅色深色模式都是深底白字（路由里套了 ForcedDarkTheme）。歌词（P2-8）：宽的时候在右边，窄的时候和封面切换。
class NowPlayingPage extends ConsumerStatefulWidget {
  const NowPlayingPage({super.key});

  @override
  ConsumerState<NowPlayingPage> createState() => _NowPlayingPageState();
}

class _NowPlayingPageState extends ConsumerState<NowPlayingPage> {
  final _pageKey = GlobalKey();
  final _coverKey = GlobalKey();

  /// 大封面在页面里的位置（布局好以后量出来，飞的封面往这里飞）
  Rect? _coverTarget;
  bool _closing = false;

  /// 窄的时候：显示歌词（不是封面）
  bool _showLyrics = false;

  void _toggleLyrics() => setState(() => _showLyrics = !_showLyrics);

  void _close() {
    if (_closing) return;
    _closing = true;
    unawaited(Navigator.of(context).maybePop());
  }

  void _measureCover() {
    final page = _pageKey.currentContext?.findRenderObject() as RenderBox?;
    final cover = _coverKey.currentContext?.findRenderObject() as RenderBox?;
    if (page == null || cover == null || !cover.hasSize) return;
    final rect = cover.localToGlobal(Offset.zero, ancestor: page) & cover.size;
    if (rect != _coverTarget && mounted) setState(() => _coverTarget = rect);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final player = ref.watch(musicPlayerProvider);
    final library = ref.watch(musicLibraryProvider);
    final useCover = ref.watch(
      musicSettingsProvider.select((s) => s.coverBackground),
    );
    final route = NowPlayingRoute.of(context);
    final mobile = t.formFactor == FormFactor.mobile;

    return PlayerStateBuilder(
      player: player,
      builder: (context, state) {
        final track = state.track;
        if (track == null) {
          // 队列被清空了：没东西可放，收起
          WidgetsBinding.instance.addPostFrameCallback((_) => _close());
          return const SizedBox.expand();
        }
        WidgetsBinding.instance.addPostFrameCallback((_) => _measureCover());
        final palette = useCover
            ? ref.watch(coverPaletteProvider(track.coverFile)).value
            : null;
        final cover = _BigCover(
          imageKey: _coverKey,
          library: library,
          track: track,
          playing: state.playing,
          hidden: route?.coverRect != null,
        );

        Widget body = LayoutBuilder(
          builder: (context, box) {
            final wide =
                !mobile && box.maxWidth >= NowPlayingSizes.twoColumnMinWidth;
            // 显示着歌词（封面不在）时没有地方可飞
            final canFly =
                route?.coverRect != null &&
                _coverTarget != null &&
                (wide || !_showLyrics);
            return Stack(
              key: _pageKey,
              children: [
                Positioned.fill(child: NowPlayingBackground(palette: palette)),
                SafeArea(
                  child: NowPlayingLayout(
                    player: player,
                    state: state,
                    cover: cover,
                    wide: wide,
                    mobile: mobile,
                    showLyrics: _showLyrics,
                    onToggleLyrics: _toggleLyrics,
                    onClose: _close,
                  ),
                ),
                if (canFly)
                  _FlyingCover(
                    route: route!,
                    origin: route.coverRect!,
                    target: _coverTarget!,
                    height: box.maxHeight,
                    library: library,
                    track: track,
                  ),
              ],
            );
          },
        );

        if (mobile && route != null) {
          body = GestureDetector(
            onVerticalDragStart: (_) => route.dragStart(),
            onVerticalDragUpdate: (d) =>
                route.dragUpdate((d.primaryDelta ?? 0) / context.size!.height),
            onVerticalDragEnd: (d) => route.dragEnd(d.primaryVelocity ?? 0),
            onVerticalDragCancel: () => route.dragEnd(0),
            // 左右滑：在封面和歌词之间切换
            onHorizontalDragEnd: (d) {
              final v = d.primaryVelocity ?? 0;
              if (v.abs() < NowPlayingSizes.dismissVelocity) return;
              if ((v < 0) != _showLyrics) _toggleLyrics();
            },
            child: body,
          );
        }
        return CallbackShortcuts(
          bindings: {const SingleActivator(LogicalKeyboardKey.escape): _close},
          child: Focus(autofocus: true, child: body),
        );
      },
    );
  }
}

/// 大封面：暂停时缩小一点、阴影变淡。[hidden] 时由飞的封面代替（打开和收起的动画里）
class _BigCover extends StatelessWidget {
  const _BigCover({
    required this.imageKey,
    required this.library,
    required this.track,
    required this.playing,
    required this.hidden,
  });

  /// 量封面位置用（放在缩放外面，量到的是没缩小时的位置）
  final GlobalKey imageKey;
  final MusicLibrary library;
  final TrackRow track;
  final bool playing;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final route = NowPlayingRoute.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        final size = math.min(box.maxWidth, box.maxHeight);
        final scaled = AnimatedScale(
          scale: playing ? 1 : NowPlayingSizes.pausedCoverScale,
          duration: AppMotion.standard,
          curve: AppMotion.standardCurve,
          child: TrackCover(
            file: track.coverFile == null
                ? null
                : library.coverFile(track.coverFile!),
            size: size,
            radius: t.radii.lg,
            shadow: playing,
          ),
        );
        final image = SizedBox.square(
          key: imageKey,
          dimension: size,
          child: scaled,
        );
        final animation = route?.animation;
        if (!hidden || animation == null) return Center(child: image);
        // 动画进行中隐藏，飞的封面落到位以后再出现
        return Center(
          child: AnimatedBuilder(
            animation: animation,
            builder: (context, child) =>
                Opacity(opacity: route!.progress >= 1 ? 1 : 0, child: child),
            child: image,
          ),
        );
      },
    );
  }
}

/// 打开和收起时，封面在播放条的小图和大图之间「飞」
class _FlyingCover extends StatelessWidget {
  const _FlyingCover({
    required this.route,
    required this.origin,
    required this.target,
    required this.height,
    required this.library,
    required this.track,
  });

  final NowPlayingRoute route;
  final Rect origin;
  final Rect target;
  final double height;
  final MusicLibrary library;
  final TrackRow track;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return AnimatedBuilder(
      animation: route.animation!,
      builder: (context, _) {
        final p = route.progress;
        if (p >= 1) return const SizedBox.shrink();
        // 整页正往下滑 (1-p)×高度；起点换算到页面自己的坐标里
        final from = origin.translate(0, -(1 - p) * height);
        final rect = Rect.lerp(from, target, p)!;
        return Positioned.fromRect(
          rect: rect,
          child: TrackCover(
            file: track.coverFile == null
                ? null
                : library.coverFile(track.coverFile!),
            size: target.width,
            radius: t.radii.lg,
          ),
        );
      },
    );
  }
}
