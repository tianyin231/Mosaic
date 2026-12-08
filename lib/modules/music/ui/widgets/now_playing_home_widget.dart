import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/module/module_providers.dart';
import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/home_widget_card.dart';
import 'package:mosaic/design/components/pressable.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/controls.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/music/data/music_library.dart';
import 'package:mosaic/modules/music/data/music_library_owner.dart';
import 'package:mosaic/modules/music/data/music_player.dart';
import 'package:mosaic/modules/music/ui/controllers/music_actions.dart';
import 'package:mosaic/modules/music/ui/controllers/music_providers.dart';
import 'package:mosaic/modules/music/ui/controllers/player_providers.dart';
import 'package:mosaic/modules/music/ui/pages/now_playing_route.dart';
import 'package:mosaic/modules/music/ui/widgets/player_controls.dart';
import 'package:mosaic/modules/music/ui/widgets/track_cover.dart';

/// 首页小组件「正在播放」（P2-11，docs/modules/music.md 第 4 节）：
/// 封面 + 歌名 / 艺人 · 专辑 + 上一首 / 播放 / 下一首 + 进度（带时间，能拖）。点封面和歌名打开正在播放页。
/// 格子宽时横着排；窄时大封面在上、按钮在下（UI-4）。
/// 没放过歌时是「随便听听」按钮（随机播放全部）。
///
/// **不为了它去初始化音乐模块**（不然每次打开 App 都要打开曲库、检查新歌）：模块还没初始化时只读设置——
/// 上次在放歌的话，外壳启动后会在后台初始化（挂件的 initEarly），这里先空着等它；
/// 没放过歌就显示「随便听听」，点了才初始化。
class NowPlayingHomeWidget extends ConsumerWidget {
  const NowPlayingHomeWidget({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ready = ref.watch(moduleIsReadyProvider(musicModuleId));
    final hadQueue =
        ref
            .watch(moduleContextProvider(musicModuleId))
            .settings
            .getBool(PlayerSettingKeys.hasQueue) ??
        false;
    return HomeWidgetCard(
      title: context.l10n.music_nowPlaying,
      child: ready
          ? _Live(hadQueue: hadQueue)
          : hadQueue
          ? const _Waiting()
          : const _Idle(),
    );
  }
}

/// 模块初始化好了：跟着播放器
class _Live extends ConsumerWidget {
  const _Live({required this.hadQueue});

  final bool hadQueue;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final player = ref.watch(musicPlayerProvider);
    final library = ref.watch(musicLibraryProvider);
    return PlayerStateBuilder(
      player: player,
      builder: (context, state) {
        if (state.track != null) {
          return _Playing(player: player, state: state, library: library);
        }
        // 上次的队列还在恢复：先空着（不闪一下「随便听听」）
        return hadQueue ? const _Waiting() : const _Idle();
      },
    );
  }
}

class _Waiting extends StatelessWidget {
  const _Waiting();

  @override
  Widget build(BuildContext context) =>
      const SizedBox(height: CoverSizes.homeWidget);
}

class _Playing extends StatefulWidget {
  const _Playing({
    required this.player,
    required this.state,
    required this.library,
  });

  final MusicPlayer player;
  final PlayerState state;
  final MusicLibrary library;

  @override
  State<_Playing> createState() => _PlayingState();
}

class _PlayingState extends State<_Playing> {
  /// 手机上大封面从这里飞出来
  final _coverKey = GlobalKey();

  void _open() {
    final box = _coverKey.currentContext?.findRenderObject() as RenderBox?;
    final rect = box == null || !box.hasSize
        ? null
        : box.localToGlobal(Offset.zero) & box.size;
    unawaited(openNowPlaying(context, coverRect: rect));
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final l10n = context.l10n;
    final state = widget.state;
    final player = widget.player;
    final track = state.track!;
    final cover = track.coverFile;
    final details = [
      track.artist ?? l10n.music_unknownArtist,
      ?track.album,
    ].join(' · ');
    final buttonSize = t.formFactor == FormFactor.mobile
        ? null
        : PlayerBarSizes.playButton;

    // 封面 + 歌名、艺人 · 专辑；点了打开正在播放页
    Widget info({required double coverSize, required int lines}) => Pressable(
      onPressed: _open,
      pressScale: null,
      semanticLabel: l10n.music_openPlayer,
      builder: (context, _) => Row(
        children: [
          KeyedSubtree(
            key: _coverKey,
            child: TrackCover(
              file: cover == null ? null : widget.library.coverFile(cover),
              size: coverSize,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  track.title,
                  maxLines: lines,
                  overflow: TextOverflow.ellipsis,
                  style: t.text.body.copyWith(fontWeight: FontWeight.w600),
                ),
                Text(
                  details,
                  maxLines: lines,
                  overflow: TextOverflow.ellipsis,
                  style: t.text.callout.copyWith(color: t.colors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    final controls = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppIconButton(
          icon: AppIcons.skipBackFill,
          tooltip: l10n.music_previous,
          size: buttonSize,
          onPressed: () => unawaited(player.previous()),
        ),
        PlayPauseButton(player: player, playing: state.playing),
        AppIconButton(
          icon: AppIcons.skipForwardFill,
          tooltip: l10n.music_next,
          size: buttonSize,
          onPressed: state.hasNext ? () => unawaited(player.next()) : null,
        ),
      ],
    );
    final progress = ProgressBar(player: player, duration: state.duration);

    return LayoutBuilder(
      builder: (context, box) {
        if (box.maxWidth >= ControlSizes.homeWidgetRowWidth) {
          // 宽：封面、歌名 | 按钮；下面是进度（带时间，能拖）
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: info(coverSize: CoverSizes.homeWidget, lines: 1),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  controls,
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              progress,
            ],
          );
        }
        // 窄：大封面 + 歌名（最多两行）；进度；按钮在下面居中
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            info(coverSize: CoverSizes.homeWidgetLarge, lines: 2),
            const SizedBox(height: AppSpacing.md),
            progress,
            Center(child: controls),
          ],
        );
      },
    );
  }
}

/// 没放过歌：图标 + 一句说明 +「随便听听」
class _Idle extends StatelessWidget {
  const _Idle();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return HomeWidgetEmpty(
      icon: AppIcons.musicNotes,
      title: l10n.music_nothingPlaying,
      message: l10n.music_nothingPlayingHint,
      action: AppButton(
        label: l10n.music_shuffleAnything,
        icon: AppIcons.shuffle,
        variant: AppButtonVariant.primary,
        // 点了以后音乐模块才初始化，这个小组件会换成别的样子（这里的 context 就没了）：
        // 用最外层导航栈的 context，后面还要弹提示、跳页面
        onPressed: () => unawaited(
          MusicActions.shuffleAll(
            Navigator.of(context, rootNavigator: true).context,
          ),
        ),
      ),
    );
  }
}
