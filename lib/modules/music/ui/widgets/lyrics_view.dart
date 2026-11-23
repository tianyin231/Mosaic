import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/module/module_providers.dart';
import 'package:mosaic/design/components/pressable.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/motion.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/music/data/library_database.dart';
import 'package:mosaic/modules/music/data/lyrics_loader.dart';
import 'package:mosaic/modules/music/data/music_library_owner.dart';
import 'package:mosaic/modules/music/data/music_player.dart';
import 'package:mosaic/modules/music/domain/lyrics.dart';

/// 一首歌的歌词（同名 .lrc 优先，没有就用内嵌的）。离开正在播放页就释放
final lyricsProvider = FutureProvider.autoDispose.family<Lyrics?, TrackRow>(
  (ref, row) => loadLyrics(
    row.path,
    hasEmbedded: row.hasLyrics,
    log: ref.read(moduleContextProvider(musicModuleId)).log,
  ),
  retry: (_, _) => null,
);

/// 歌词（正在播放页里，P2-8）：
/// - 有时间轴：当前行高亮、放大，其他行缩小变淡；跟着播放平滑滚动，当前行停在上面三分之一左右
/// - 点一行就跳到那里（暂停着也会开始放）
/// - 用户自己滚动后，3 秒内不自动滚
/// - 没有时间轴：整段显示，可以滚动
/// - 没有歌词：说明怎么加
class LyricsView extends ConsumerStatefulWidget {
  const LyricsView({super.key, required this.player, required this.track});

  final MusicPlayer player;
  final TrackRow track;

  @override
  ConsumerState<LyricsView> createState() => _LyricsViewState();
}

class _LyricsViewState extends ConsumerState<LyricsView> {
  final _scroll = ScrollController();
  List<GlobalKey> _keys = const [];
  Lyrics? _lyrics;
  int _index = -1;
  DateTime _followAfter = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    widget.player.position.addListener(_onPosition);
  }

  @override
  void didUpdateWidget(LyricsView old) {
    super.didUpdateWidget(old);
    if (old.player != widget.player) {
      old.player.position.removeListener(_onPosition);
      widget.player.position.addListener(_onPosition);
    }
    if (old.track != widget.track) {
      _index = -1;
      if (_scroll.hasClients) _scroll.jumpTo(0);
    }
  }

  @override
  void dispose() {
    widget.player.position.removeListener(_onPosition);
    _scroll.dispose();
    super.dispose();
  }

  void _onPosition() {
    final lyrics = _lyrics;
    if (lyrics == null || !lyrics.synced) return;
    final i = lyrics.indexAt(widget.player.position.value);
    if (i == _index) return;
    setState(() => _index = i);
    _follow();
  }

  /// 让当前行滚到 [NowPlayingSizes.lyricsAnchor] 的位置
  void _follow({bool animate = true}) {
    if (DateTime.now().isBefore(_followAfter)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final i = _index < 0 ? 0 : _index;
      if (!mounted || i >= _keys.length) return;
      final target = _keys[i].currentContext;
      if (target == null) return;
      final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
      unawaited(
        Scrollable.ensureVisible(
          target,
          alignment: NowPlayingSizes.lyricsAnchor,
          duration: animate && !still ? AppMotion.page : Duration.zero,
          curve: AppMotion.pageCurve,
        ),
      );
    });
  }

  void _seekTo(LyricLine line) {
    // 点了一行：马上跟过去，不管刚才有没有手动滚
    _followAfter = DateTime.fromMillisecondsSinceEpoch(0);
    unawaited(widget.player.seek(line.time));
    if (!widget.player.state.value.playing) {
      unawaited(widget.player.play());
    }
  }

  @override
  Widget build(BuildContext context) {
    final lyrics = ref.watch(lyricsProvider(widget.track));
    return lyrics.when(
      loading: () => const SizedBox.expand(),
      error: (_, _) => const _NoLyrics(),
      data: (l) {
        if (l != _lyrics) {
          _lyrics = l;
          _keys = [for (final _ in l?.lines ?? const []) GlobalKey()];
          if (l != null && l.synced) {
            _index = l.indexAt(widget.player.position.value);
            _follow(animate: false);
          }
        }
        if (l == null) return const _NoLyrics();
        return _list(context, l);
      },
    );
  }

  Widget _list(BuildContext context, Lyrics l) {
    final t = context.tokens;
    return LayoutBuilder(
      builder: (context, box) {
        final h = box.maxHeight;
        final list = NotificationListener<UserScrollNotification>(
          onNotification: (n) {
            if (n.direction != ScrollDirection.idle) {
              _followAfter = DateTime.now().add(AppMotion.lyricsResumeFollow);
            }
            return false;
          },
          child: SingleChildScrollView(
            controller: _scroll,
            padding: EdgeInsets.only(
              top: l.synced ? h * NowPlayingSizes.lyricsAnchor : AppSpacing.lg,
              bottom: l.synced
                  ? h * (1 - NowPlayingSizes.lyricsAnchor)
                  : AppSpacing.lg,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < l.lines.length; i++)
                  _LineTile(
                    key: _keys[i],
                    line: l.lines[i],
                    synced: l.synced,
                    current: i == _index,
                    onTap: l.synced ? () => _seekTo(l.lines[i]) : null,
                  ),
              ],
            ),
          ),
        );
        // 上下边缘淡出
        return ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (rect) => LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              t.colors.textPrimary.withValues(alpha: 0),
              t.colors.textPrimary,
              t.colors.textPrimary,
              t.colors.textPrimary.withValues(alpha: 0),
            ],
            stops: const [
              0,
              NowPlayingSizes.lyricsFadeEdge,
              1 - NowPlayingSizes.lyricsFadeEdge,
              1,
            ],
          ).createShader(rect),
          child: list,
        );
      },
    );
  }
}

class _LineTile extends StatelessWidget {
  const _LineTile({
    super.key,
    required this.line,
    required this.synced,
    required this.current,
    required this.onTap,
  });

  final LyricLine line;
  final bool synced;
  final bool current;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final l10n = context.l10n;
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final text = line.text.isEmpty ? l10n.music_lyricsInterlude : line.text;
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          text,
          style: synced
              ? t.text.title
              : t.text.headline.copyWith(fontWeight: FontWeight.w500),
        ),
        if (line.translation != null)
          Text(
            line.translation!,
            style: t.text.body.copyWith(color: t.colors.textSecondary),
          ),
      ],
    );
    if (!synced) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
        child: content,
      );
    }
    final emphasized = AnimatedOpacity(
      opacity: current ? 1 : NowPlayingSizes.lyricInactiveOpacity,
      duration: AppMotion.standard,
      child: AnimatedScale(
        scale: current || still ? 1 : NowPlayingSizes.lyricInactiveScale,
        alignment: Alignment.centerLeft,
        duration: AppMotion.standard,
        curve: AppMotion.standardCurve,
        child: content,
      ),
    );
    return Pressable(
      onPressed: onTap,
      pressScale: null,
      semanticLabel: '${l10n.music_seekToLine}：$text',
      builder: (context, states) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: emphasized,
      ),
    );
  }
}

class _NoLyrics extends StatelessWidget {
  const _NoLyrics();

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final l10n = context.l10n;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.music_noLyrics, style: t.text.headline),
            const SizedBox(height: AppSpacing.xs),
            Text(
              l10n.music_noLyricsHint,
              textAlign: TextAlign.center,
              style: t.text.callout.copyWith(color: t.colors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
