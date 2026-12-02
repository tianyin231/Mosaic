import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/services/media/audio_focus.dart';
import 'package:mosaic/core/services/media/media_session.dart';

/// 在 App 里出声的一方：音乐、某个脚本插件、以后的视频（ADR-0020）
abstract interface class PlaybackClient {
  /// 别人开始放了：暂停（进度留着，不要自己接着放）
  void onYield();

  /// 系统媒体控制发来的操作（通知栏、锁屏、媒体键、耳机线控）。
  /// 只有拿着播放权的才收到；没人拿着时交给 [PlaybackCoordinator.setDefault] 的那个
  void onMediaCommand(MediaCommand command);

  /// 音频焦点（安卓：来电、别的 App 出声、拔耳机）。只有拿着播放权的才收到
  void onAudioFocus(AudioFocusEvent event);
}

/// 谁在播放（ADR-0020）：**一次只放一个**，谁开始放谁接管，原来的暂停。
///
/// 系统媒体控制和音频焦点整个 App 只有一个，都经过这里：
/// - 要出声之前 [claim]（顺便向系统申请音频焦点）
/// - 告诉系统在放什么用 [show] / [update] / [clear]：不拿着播放权时调了也没用
/// - 不再放了（停止、模块关掉）用 [release]
class PlaybackCoordinator {
  PlaybackCoordinator({required this.session, required this.focus}) {
    _subs
      ..add(session.commands.listen(_onCommand))
      ..add(focus.events.listen(_onFocus));
  }

  final MediaSession session;
  final AudioFocus focus;
  final List<StreamSubscription<Object?>> _subs = [];

  PlaybackClient? _owner;
  PlaybackClient? _default;

  /// 现在拿着播放权的
  PlaybackClient? get owner => _owner;

  bool isOwner(PlaybackClient client) => identical(_owner, client);

  /// 没人拿着播放权时，系统的操作交给谁（比如刚打开 App 就按耳机键：音乐接着放）
  void setDefault(PlaybackClient client) => _default = client;

  /// 要开始出声了：向系统申请音频焦点，拿到播放权，原来拿着的 [PlaybackClient.onYield]。
  /// 系统不让出声（正在打电话）时返回 false，播放权不变
  Future<bool> claim(PlaybackClient client) async {
    if (!await focus.activate()) return false;
    final previous = _owner;
    if (identical(previous, client)) return true;
    _owner = client;
    previous?.onYield();
    return true;
  }

  /// 不放了（停下、关掉、卸载）：交出播放权，系统媒体控制上的东西去掉。不拿着时什么都不做
  void release(PlaybackClient client) {
    if (!isOwner(client)) return;
    _owner = null;
    session.clear();
  }

  /// 这个播放的一方不在了（模块关掉）：交出播放权，也不再是「默认」
  void detach(PlaybackClient client) {
    release(client);
    if (identical(_default, client)) _default = null;
  }

  /// 显示在放什么（[MediaSession.show]）
  void show(PlaybackClient client, MediaInfo? info) {
    if (isOwner(client)) session.show(info);
  }

  /// 更新播放状态（[MediaSession.update]）
  void update(
    PlaybackClient client, {
    required bool playing,
    required Duration position,
    bool canSkipPrevious = true,
    bool canSkipNext = true,
  }) {
    if (!isOwner(client)) return;
    session.update(
      playing: playing,
      position: position,
      canSkipPrevious: canSkipPrevious,
      canSkipNext: canSkipNext,
    );
  }

  /// 去掉系统媒体控制上的东西，但还拿着播放权（[MediaSession.clear]）
  void clear(PlaybackClient client) {
    if (isOwner(client)) session.clear();
  }

  void _onCommand(MediaCommand command) =>
      (_owner ?? _default)?.onMediaCommand(command);

  void _onFocus(AudioFocusEvent event) => _owner?.onAudioFocus(event);

  void dispose() {
    for (final s in _subs) {
      unawaited(s.cancel());
    }
  }
}

/// 整个 App 一个（ADR-0020）。由 [mediaSessionProvider] 和 [audioFocusProvider] 组成
final playbackCoordinatorProvider = Provider<PlaybackCoordinator>((ref) {
  final coordinator = PlaybackCoordinator(
    session: ref.watch(mediaSessionProvider),
    focus: ref.watch(audioFocusProvider),
  );
  ref.onDispose(coordinator.dispose);
  return coordinator;
});
