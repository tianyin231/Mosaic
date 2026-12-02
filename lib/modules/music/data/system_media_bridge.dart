import 'dart:async';

import 'package:mosaic/core/services/media/audio_focus.dart';
import 'package:mosaic/core/services/media/media_session.dart';
import 'package:mosaic/core/services/media/playback_coordinator.dart';
import 'package:mosaic/modules/music/data/library_database.dart';
import 'package:mosaic/modules/music/data/music_player.dart';

/// 播放器和系统之间的桥（P2-10，docs/modules/music.md 第 4 节「系统集成」）：
///
/// - 把正在放的歌、播放状态告诉系统：安卓通知栏和锁屏、Windows 媒体卡片
/// - 系统发来的操作（通知栏按钮、媒体键、耳机线控、锁屏拖进度）变成播放器的操作
/// - 音频焦点（安卓，ADR-0011）：来电、别的 App 出声时暂停，打断结束后接着放；
///   导航播报时压低音量；拔耳机马上暂停
/// - 和 App 里别的播放（脚本插件）一次只放一个（ADR-0020）：都经过 [PlaybackCoordinator]，
///   开始放之前 [claim]；别人接管时暂停，系统媒体控制交给别人
///
/// 这次打开 App 以后还没真正放过歌时，不去打扰系统（安卓不弹通知）。
class SystemMediaBridge implements PlaybackClient {
  SystemMediaBridge({
    required this.player,
    required this.coordinator,
    required this.coverPath,
    this.onFirstPlay,
  });

  final MusicPlayer player;
  final PlaybackCoordinator coordinator;

  /// 封面文件（`covers/` 里的文件名）的完整路径。系统只认文件
  final String Function(String coverFile) coverPath;

  /// 这次打开 App 后第一次开始出声时调用一次（安卓 13 以上在这时申请通知权限）
  final Future<void> Function()? onFirstPlay;

  /// 系统那边显示着的（只在拿着播放权时有）
  MediaInfo? _shown;
  bool? _lastPlaying;
  bool? _lastHasNext;
  Duration _lastPosition = Duration.zero;
  final Stopwatch _sinceUpdate = Stopwatch();
  bool _pausedByFocus = false;
  bool _askedFirstPlay = false;

  void start() {
    player.state.addListener(_sync);
    player.position.addListener(_onPosition);
    // 刚打开 App、谁都还没放时，耳机键交给音乐
    coordinator.setDefault(this);
  }

  /// 要开始出声了（[MusicPlayer.beforePlay]）：拿播放权，别人在放的暂停。
  /// 系统不让出声（正在打电话）时返回 false
  Future<bool> claim() => coordinator.claim(this);

  void _forgetShown() {
    _shown = null;
    _lastPlaying = null;
  }

  /// 别人接管了：系统那边显示的换成别人的，忘掉我们显示过什么（拿回来时 [_sync] 重新告诉系统）
  @override
  void onYield() {
    _forgetShown();
    _pausedByFocus = false;
    if (player.state.value.playing) unawaited(player.pause());
  }

  void _sync() {
    final s = player.state.value;
    final track = s.track;
    if (track == null) {
      if (_shown != null) coordinator.clear(this);
      _forgetShown();
      return;
    }
    // 别人在放：系统媒体控制是别人的
    if (!player.engineStarted || !coordinator.isOwner(this)) return;
    if (s.playing) {
      _pausedByFocus = false;
      if (!_askedFirstPlay) {
        _askedFirstPlay = true;
        unawaited(onFirstPlay?.call());
      }
    }

    final info = _infoOf(track, s.duration);
    final changed = info != _shown;
    if (changed) {
      coordinator.show(this, info);
      _shown = info;
    }
    if (changed || s.playing != _lastPlaying || s.hasNext != _lastHasNext) {
      _update(s);
    }
  }

  MediaInfo _infoOf(TrackRow t, Duration duration) => MediaInfo(
    id: t.path,
    title: t.title,
    artist: t.artist,
    album: t.album,
    duration: duration > Duration.zero ? duration : null,
    artFile: t.coverFile == null ? null : coverPath(t.coverFile!),
  );

  void _update(PlayerState s) {
    _lastPlaying = s.playing;
    _lastHasNext = s.hasNext;
    _lastPosition = player.position.value;
    _sinceUpdate
      ..reset()
      ..start();
    coordinator.update(
      this,
      playing: s.playing,
      position: _lastPosition,
      canSkipNext: s.hasNext,
    );
  }

  /// 系统自己会按时间往前走进度，只在「跳了」（拖进度、切歌后从头开始）时告诉它
  void _onPosition() {
    if (_shown == null) return;
    final s = player.state.value;
    final expected =
        _lastPosition + (s.playing ? _sinceUpdate.elapsed : Duration.zero);
    final drift = (player.position.value - expected).abs();
    if (drift > const Duration(seconds: 2)) _update(s);
  }

  @override
  void onMediaCommand(MediaCommand c) {
    switch (c) {
      case MediaPlay():
        unawaited(player.play());
      case MediaPause():
        unawaited(player.pause());
      case MediaSkipNext():
        unawaited(player.next());
      case MediaSkipPrevious():
        unawaited(player.previous());
      case MediaSeek(:final position):
        unawaited(player.seek(position));
      case MediaStop():
        // 安卓上划掉通知：暂停，去掉通知（下次播放时再出来）
        unawaited(player.pause());
        coordinator.clear(this);
        _forgetShown();
    }
  }

  @override
  void onAudioFocus(AudioFocusEvent e) {
    final playing = player.state.value.playing;
    switch (e) {
      case AudioFocusEvent.pause:
        if (playing) {
          unawaited(player.pause());
          _pausedByFocus = true;
        }
      case AudioFocusEvent.resume:
        if (_pausedByFocus) {
          _pausedByFocus = false;
          unawaited(player.play());
        }
      case AudioFocusEvent.duck:
        unawaited(player.setDucked(true));
      case AudioFocusEvent.unduck:
        unawaited(player.setDucked(false));
      case AudioFocusEvent.becomingNoisy:
        _pausedByFocus = false;
        if (playing) unawaited(player.pause());
    }
  }

  Future<void> dispose() async {
    player.state.removeListener(_sync);
    player.position.removeListener(_onPosition);
    coordinator.detach(this);
  }
}
