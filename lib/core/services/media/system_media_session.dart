import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';

import 'package:mosaic/core/log/log.dart';
import 'package:mosaic/core/services/media/media_session.dart';

final _log = appLogger('media.session');

/// 用 audio_service 实现的系统媒体控制（ADR-0009）：
/// 安卓上是通知栏、锁屏、耳机线控和后台播放服务；Windows 上由 audio_service_win 接到媒体卡片和键盘媒体键。
///
/// [start] 不等系统那边准备好就返回（不拖慢启动）；准备好之前调用 [show] / [update]，
/// 准备好以后系统会直接拿到最新的状态。
class SystemMediaSession implements MediaSession {
  SystemMediaSession._(this.handler);

  /// 启动时调用一次（audio_service 要求在 App 启动时注册，这样冷启动时点通知栏也能接上）。
  ///
  /// [notificationChannelName] 是安卓「设置 → 通知」里显示的类别名。
  static SystemMediaSession start({required String notificationChannelName}) {
    final handler = MosaicAudioHandler();
    unawaited(_register(handler, notificationChannelName));
    return SystemMediaSession._(handler);
  }

  static Future<void> _register(MosaicAudioHandler handler, String name) async {
    try {
      await AudioService.init(
        builder: () => handler,
        config: AudioServiceConfig(
          androidNotificationChannelId: 'com.mosaic.mosaic.channel.media',
          androidNotificationChannelName: name,
        ),
      );
    } on Object catch (e, s) {
      // 不支持的平台（比如 Linux）或者配置有问题：App 照常能用，只是没有系统媒体控制
      _log.warning('系统媒体控制注册失败', e, s);
    }
  }

  @visibleForTesting
  final MosaicAudioHandler handler;

  @override
  Stream<MediaCommand> get commands => handler.commands;

  @override
  void show(MediaInfo? info) => handler.showItem(info);

  @override
  void update({
    required bool playing,
    required Duration position,
    bool canSkipPrevious = true,
    bool canSkipNext = true,
  }) => handler.updateState(
    playing: playing,
    position: position,
    canSkipPrevious: canSkipPrevious,
    canSkipNext: canSkipNext,
  );

  @override
  void clear() => handler.clearAll();
}

/// 系统和 App 之间的桥：系统按了什么键，就变成一个 [MediaCommand] 发出去；
/// App 告诉它在放什么、放到哪，它再转告系统。自己不播放任何东西。
///
/// 耳机线控（只有一个键的有线耳机）：按一下播放 / 暂停，连按两下下一首，连按三下上一首。
/// 蓝牙耳机有单独的「下一首」「上一首」键，系统直接发对应的命令。
@visibleForTesting
class MosaicAudioHandler extends BaseAudioHandler {
  MosaicAudioHandler({
    this.multiClickWindow = const Duration(milliseconds: 400),
  });

  /// 连按之间最多隔多久算「连按」（单击要等这么久才知道不是连按）
  final Duration multiClickWindow;
  int _clicks = 0;
  Timer? _clickTimer;

  // 跟着 App 活到最后，不用关
  // ignore: close_sinks
  final StreamController<MediaCommand> _commands = StreamController.broadcast();

  Stream<MediaCommand> get commands => _commands.stream;

  @override
  Future<void> play() async => _commands.add(const MediaPlay());

  @override
  Future<void> pause() async => _commands.add(const MediaPause());

  @override
  Future<void> skipToNext() async => _commands.add(const MediaSkipNext());

  @override
  Future<void> skipToPrevious() async =>
      _commands.add(const MediaSkipPrevious());

  @override
  Future<void> seek(Duration position) async =>
      _commands.add(MediaSeek(position));

  @override
  Future<void> click([MediaButton button = MediaButton.media]) async {
    if (button != MediaButton.media) return super.click(button);
    _clicks++;
    _clickTimer?.cancel();
    _clickTimer = Timer(multiClickWindow, () {
      final n = _clicks;
      _clicks = 0;
      _commands.add(switch (n) {
        1 =>
          playbackState.value.playing ? const MediaPause() : const MediaPlay(),
        2 => const MediaSkipNext(),
        _ => const MediaSkipPrevious(),
      });
    });
  }

  // 默认实现会把状态改成 idle（去掉通知）。由 App 决定要不要 clear，这里只转告
  @override
  Future<void> stop() async => _commands.add(const MediaStop());

  void showItem(MediaInfo? info) {
    mediaItem.add(
      info == null
          ? null
          : MediaItem(
              id: info.id,
              title: info.title,
              artist: info.artist,
              album: info.album,
              duration: info.duration,
              artUri: info.artFile == null ? null : File(info.artFile!).uri,
            ),
    );
  }

  void updateState({
    required bool playing,
    required Duration position,
    required bool canSkipPrevious,
    required bool canSkipNext,
  }) {
    final controls = [
      if (canSkipPrevious) MediaControl.skipToPrevious,
      if (playing) MediaControl.pause else MediaControl.play,
      if (canSkipNext) MediaControl.skipToNext,
    ];
    playbackState.add(
      playbackState.value.copyWith(
        controls: controls,
        systemActions: const {MediaAction.seek},
        // 安卓折叠起来的通知最多放 3 个按钮
        androidCompactActionIndices: [
          for (var i = 0; i < controls.length && i < 3; i++) i,
        ],
        processingState: AudioProcessingState.ready,
        playing: playing,
        updatePosition: position,
      ),
    );
  }

  void clearAll() {
    mediaItem.add(null);
    playbackState.add(
      playbackState.value.copyWith(
        controls: const [],
        processingState: AudioProcessingState.idle,
        playing: false,
        updatePosition: Duration.zero,
      ),
    );
  }
}
