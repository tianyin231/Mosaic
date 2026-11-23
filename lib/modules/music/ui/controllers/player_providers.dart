import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/module/module_providers.dart';
import 'package:mosaic/core/platform/notification_access.dart';
import 'package:mosaic/core/services/media/audio_focus.dart';
import 'package:mosaic/core/services/media/media_player.dart';
import 'package:mosaic/core/services/media/media_session.dart';
import 'package:mosaic/modules/music/data/music_library_owner.dart';
import 'package:mosaic/modules/music/data/music_player.dart';
import 'package:mosaic/modules/music/data/playback_store.dart';
import 'package:mosaic/modules/music/data/system_media_bridge.dart';
import 'package:mosaic/modules/music/ui/controllers/music_providers.dart';

/// 音乐播放器（P2-6）。常驻：离开音乐页也接着放；模块关掉时跟着曲库一起释放。
///
/// 第一次用到时恢复上次的队列和位置（不开始放）。播放引擎等第一次真正播放时才创建。
/// 同时接上系统媒体控制和音频焦点（P2-10，[SystemMediaBridge]）。
final musicPlayerProvider = Provider<MusicPlayer>((ref) {
  final library = ref.watch(musicLibraryProvider);
  final context = ref.watch(moduleContextProvider(musicModuleId));
  final focus = ref.read(audioFocusProvider);
  final notifications = ref.read(notificationAccessProvider);
  final player = MusicPlayer(
    // 用到时才读：测试里没有覆盖它时，不播放就不会出错
    createEngine: () => ref.read(mediaPlayerFactoryProvider)(),
    db: library.db,
    settings: context.settings,
    store: PlaybackStore(
      File('${context.dataDir.path}${Platform.pathSeparator}playback.json'),
      context.log,
    ),
    log: context.log,
    beforePlay: focus.activate,
  );
  final bridge = SystemMediaBridge(
    player: player,
    session: ref.read(mediaSessionProvider),
    focus: focus,
    coverPath: (name) => library.coverFile(name).path,
    onFirstPlay: () async {
      final s = context.settings;
      if (s.getBool(PlayerSettingKeys.notificationAsked) ?? false) return;
      await s.setBool(PlayerSettingKeys.notificationAsked, true);
      await notifications.request();
    },
  )..start();
  unawaited(player.restore());
  ref.onDispose(
    () => unawaited(() async {
      await bridge.dispose();
      await player.dispose();
    }()),
  );
  return player;
});

/// 迷你播放条要不要显示：队列里有歌时显示（外壳挂件的 visible，P2-9）
final musicBarVisibleProvider = NotifierProvider<_BarVisible, bool>(
  _BarVisible.new,
);

class _BarVisible extends Notifier<bool> {
  @override
  bool build() {
    final player = ref.watch(musicPlayerProvider);
    void changed() => state = player.state.value.track != null;
    player.state.addListener(changed);
    ref.onDispose(() => player.state.removeListener(changed));
    return player.state.value.track != null;
  }
}
