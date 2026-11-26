import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/core/module/module_providers.dart';
import 'package:mosaic/design/components/toast.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/music/data/library_database.dart';
import 'package:mosaic/modules/music/data/music_library_owner.dart';
import 'package:mosaic/modules/music/data/music_player.dart';
import 'package:mosaic/modules/music/ui/controllers/browse_providers.dart';
import 'package:mosaic/modules/music/ui/controllers/music_providers.dart';
import 'package:mosaic/modules/music/ui/controllers/player_providers.dart';
import 'package:mosaic/modules/music/ui/controllers/playlist_providers.dart';
import 'package:mosaic/modules/music/ui/pages/now_playing_route.dart';

/// 从音乐页面以外的地方操作播放器（命令面板、快捷键、首页小组件、搜索结果，P2-11）。
///
/// 这些地方拿到的 context 可能是最外层导航栈的，音乐模块也可能还没初始化：
/// 先初始化模块、等上次的队列恢复好，再操作。
abstract final class MusicActions {
  /// 初始化好的播放器（上次的队列已经恢复）
  static Future<MusicPlayer> player(BuildContext context) async {
    final c = ProviderScope.containerOf(context, listen: false);
    await c.read(moduleReadyProvider(musicModuleId).future);
    final p = c.read(musicPlayerProvider);
    await p.restore();
    return p;
  }

  /// 音乐模块现在是不是已经初始化好了（不会触发初始化）
  static bool isReady(BuildContext context) => ProviderScope.containerOf(
    context,
    listen: false,
  ).read(moduleIsReadyProvider(musicModuleId));

  /// 现在是不是在音乐的页面上（音乐的各个视图、专辑页……，或者正在播放页开着）
  static bool onMusicPage(BuildContext context) {
    if (NowPlayingRoute.isOpen) return true;
    final path = GoRouter.of(context).state.uri.path;
    return path == '/$musicModuleId' || path.startsWith('/$musicModuleId/');
  }

  /// 播放 / 暂停。队列是空的时提示一下
  static Future<void> togglePlay(BuildContext context) async {
    final p = await player(context);
    if (p.state.value.track == null) {
      if (context.mounted) _toast(context, context.l10n.music_nothingPlaying);
      return;
    }
    await p.togglePlay();
  }

  static Future<void> next(BuildContext context) async =>
      (await player(context)).next();

  static Future<void> previous(BuildContext context) async =>
      (await player(context)).previous();

  /// 随机播放曲库里的全部歌。曲库是空的时打开音乐页（那里可以添加文件夹）
  static Future<void> shuffleAll(BuildContext context) async {
    final p = await player(context);
    if (!context.mounted) return;
    final rows = await ProviderScope.containerOf(
      context,
      listen: false,
    ).read(musicLibraryProvider).db.allTracks();
    if (!context.mounted) return;
    if (rows.isEmpty) {
      _toast(context, context.l10n.music_libraryEmpty);
      context.go(MusicView.songs.location);
      return;
    }
    await p.playList(rows, shuffle: true);
  }

  /// 马上放这首（插到正在放的后面，原来的队列不动）
  static Future<void> playNow(BuildContext context, TrackRow track) async =>
      (await player(context)).playNow(track);

  /// 放一个音频文件（文件模块里点的，P3-5「用…打开」）：不在曲库里也能放，插到正在放的后面
  static Future<void> playFile(BuildContext context, String path) async {
    final c = ProviderScope.containerOf(context, listen: false);
    final p = await player(context);
    final track = await c.read(musicLibraryProvider).trackForFile(path);
    await p.playNow(track);
  }

  /// 打开正在播放页。队列是空的时提示一下
  static Future<void> openPlayer(BuildContext context) async {
    final p = await player(context);
    if (!context.mounted) return;
    if (p.state.value.track == null) {
      _toast(context, context.l10n.music_nothingPlaying);
      return;
    }
    await openNowPlaying(context);
  }

  /// 收藏 / 取消收藏正在放的歌（P2-12）。没在放歌时提示一下
  static Future<void> toggleFavorite(BuildContext context) async {
    final p = await player(context);
    if (!context.mounted) return;
    final track = p.state.value.track;
    final l10n = context.l10n;
    if (track == null) {
      _toast(context, l10n.music_nothingPlaying);
      return;
    }
    final c = ProviderScope.containerOf(context, listen: false);
    final liked = (await c.read(favoritesProvider.future))
        .contains(track.trackKey);
    await c
        .read(playlistStoreProvider)
        .setFavorite(track.trackKey, favorite: !liked);
    if (!context.mounted) return;
    AppToast.show(
      context,
      liked ? l10n.music_unfavorited : l10n.music_favorited,
      icon: liked ? AppIcons.heart : AppIcons.heartFill,
    );
  }

  /// 重新扫描曲库（在后台扫，马上返回）
  static void rescan(BuildContext context) {
    final c = ProviderScope.containerOf(context, listen: false);
    final controller = c.read(musicSettingsProvider.notifier);
    if (c.read(musicSettingsProvider).folders.isEmpty) {
      _toast(context, context.l10n.music_libraryEmpty);
      context.go(MusicView.songs.location);
      return;
    }
    _toast(context, context.l10n.music_rescanStarted);
    unawaited(controller.rescan());
  }

  static void _toast(BuildContext context, String message) =>
      AppToast.show(context, message, icon: AppIcons.musicNote);
}
