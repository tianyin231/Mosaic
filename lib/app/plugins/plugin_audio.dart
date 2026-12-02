import 'dart:async';

import 'package:logging/logging.dart';

import 'package:mosaic/core/services/media/audio_focus.dart';
import 'package:mosaic/core/services/media/media_player.dart';
import 'package:mosaic/core/services/media/media_session.dart';
import 'package:mosaic/core/services/media/playback_coordinator.dart';

/// 插件要放的东西
class PluginTrack {
  const PluginTrack({
    required this.source,
    required this.title,
    this.artist,
    this.coverFile,
    this.loop = false,
    this.from = Duration.zero,
  });

  /// 网址，或者 App 自己找到的本地文件路径（插件看不到）
  final String source;
  final String title;
  final String? artist;

  /// 封面（插件自己的图片，`mosaic.images`）的本地路径
  final String? coverFile;

  /// 单曲循环（白噪音）
  final bool loop;

  /// 从哪里开始
  final Duration from;
}

/// 播放器现在怎么样，交给脚本（`mosaic.audio.state()`、`state` 事件）
typedef PluginAudioState = ({
  bool loaded,
  bool playing,
  Duration position,
  Duration duration,
});

/// 一个脚本插件的播放器（P4-4c-2，ADR-0020）。和音乐一样经过 [PlaybackCoordinator]：一次只放一个。
///
/// 播放引擎第一次放的时候才创建。系统媒体控制上的「歌手」后面一定带插件名。
/// 发生了什么用 [onEvent] 告诉插件：`state`（播放 / 暂停、时长、跳转，放的时候每秒一次）、
/// `ended`（放完，不循环时）、`error`、`next` / `previous`（系统控制、耳机键）
class PluginAudio implements PlaybackClient {
  PluginAudio({
    required this.pluginId,
    required this.pluginName,
    required this.coordinator,
    required this.createPlayer,
    required this.onEvent,
    required this.log,
  });

  final String pluginId;
  final String pluginName;
  final PlaybackCoordinator coordinator;
  final MediaPlayerFactory createPlayer;
  final void Function(String event, Map<String, Object?> data) onEvent;
  final Logger log;

  /// 放的时候多久告诉插件一次进度
  static const Duration tick = Duration(seconds: 1);

  /// 导航播报时压到多少
  static const double _duckedVolume = 0.3;

  MediaPlayer? _player;
  final List<StreamSubscription<Object?>> _subs = [];
  PluginTrack? _track;
  bool _playing = false;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  Duration _reported = Duration.zero;
  double _volume = 1;
  bool _ducked = false;
  bool _pausedByFocus = false;
  bool _disposed = false;

  PluginAudioState get state => (
    loaded: _track != null,
    playing: _playing,
    position: _position,
    duration: _duration,
  );

  /// 拿着播放权：放完接着放下一个不用用户再点
  bool get isOwner => coordinator.isOwner(this);

  /// 开始放 [track]（换掉正在放的）。系统不让出声（正在打电话）时返回 false
  Future<bool> play(PluginTrack track) async {
    if (_disposed || !await coordinator.claim(this)) return false;
    final player = _player ??= _create();
    _track = track;
    _duration = Duration.zero;
    _position = track.from;
    _pausedByFocus = false;
    await player.setLooping(track.loop);
    await player.open(track.source, start: track.from);
    _show();
    return true;
  }

  /// 接着放。没有在放的东西、系统不让出声时返回 false
  Future<bool> resume() async {
    final player = _player;
    if (_disposed || player == null || _track == null) return false;
    if (!await coordinator.claim(this)) return false;
    _pausedByFocus = false;
    await player.play();
    return true;
  }

  Future<void> pause() async => _player?.pause();

  /// 停下、卸下，交出播放权（系统媒体控制上去掉）
  Future<void> stop() async {
    await _player?.stop();
    _track = null;
    _playing = false;
    _position = Duration.zero;
    _duration = Duration.zero;
    coordinator.release(this);
    _emitState();
  }

  Future<void> seek(Duration to) async {
    final player = _player;
    if (player == null || _track == null) return;
    final target = to < Duration.zero ? Duration.zero : to;
    await player.seek(target);
    _position = target;
    _update();
    _emitState();
  }

  /// 音量 0–1
  Future<void> setVolume(double value) async {
    _volume = value.clamp(0.0, 1.0);
    await _applyVolume();
  }

  Future<void> _applyVolume() async =>
      _player?.setVolume(_ducked ? _volume * _duckedVolume : _volume);

  /// 正在放的是不是这个本地文件（删掉之前要先停）
  bool isPlayingFile(String path) => _track?.source == path;

  MediaPlayer _create() {
    final player = createPlayer();
    _subs
      ..add(player.playing.listen(_onPlaying))
      ..add(player.position.listen(_onPosition))
      ..add(player.duration.listen(_onDuration))
      ..add(player.completed.listen((_) => _onCompleted()))
      ..add(player.errors.listen(_onError));
    unawaited(player.setVolume(_volume));
    return player;
  }

  void _onPlaying(bool playing) {
    if (playing == _playing) return;
    _playing = playing;
    _update();
    _emitState();
  }

  void _onPosition(Duration position) {
    _position = position;
    if (_playing && (position - _reported).abs() >= tick) _emitState();
  }

  void _onDuration(Duration duration) {
    if (duration == _duration) return;
    _duration = duration;
    // 时长变了要重新告诉系统（进度条的长度）
    _show();
    _emitState();
  }

  void _onCompleted() {
    if (_track?.loop ?? false) return;
    _playing = false;
    _update();
    _emitState();
    onEvent('ended', const {});
  }

  void _onError(String message) {
    // 详细内容里可能有路径，只记日志，不给插件
    log.info('插件的音频放不了：$message');
    onEvent('error', const {});
  }

  void _emitState() {
    if (_disposed) return;
    _reported = _position;
    onEvent('state', {
      'loaded': _track != null,
      'playing': _playing,
      'position': _position.inMilliseconds,
      'duration': _duration.inMilliseconds,
    });
  }

  void _show() {
    final track = _track;
    if (track == null) return;
    final artist = track.artist;
    coordinator.show(
      this,
      MediaInfo(
        id: 'plugin:$pluginId:${track.source}',
        title: track.title,
        // 一定带插件名：插件冒充不了别的 App
        artist: artist == null || artist.isEmpty
            ? pluginName
            : '$artist · $pluginName',
        duration: _duration > Duration.zero ? _duration : null,
        artFile: track.coverFile,
      ),
    );
    _update();
  }

  void _update() => coordinator.update(
    this,
    playing: _playing,
    position: _position,
    canSkipPrevious: true,
    canSkipNext: true,
  );

  @override
  void onYield() {
    _pausedByFocus = false;
    if (_playing) unawaited(pause());
  }

  @override
  void onMediaCommand(MediaCommand command) {
    switch (command) {
      case MediaPlay():
        unawaited(resume());
      case MediaPause():
        unawaited(pause());
      case MediaSkipNext():
        onEvent('next', const {});
      case MediaSkipPrevious():
        onEvent('previous', const {});
      case MediaSeek(:final position):
        unawaited(seek(position));
      case MediaStop():
        // 安卓上划掉通知：暂停，去掉通知
        unawaited(pause());
        coordinator.clear(this);
    }
  }

  @override
  void onAudioFocus(AudioFocusEvent event) {
    switch (event) {
      case AudioFocusEvent.pause:
        if (_playing) {
          unawaited(pause());
          _pausedByFocus = true;
        }
      case AudioFocusEvent.resume:
        if (_pausedByFocus) unawaited(resume());
      case AudioFocusEvent.duck:
        _ducked = true;
        unawaited(_applyVolume());
      case AudioFocusEvent.unduck:
        _ducked = false;
        unawaited(_applyVolume());
      case AudioFocusEvent.becomingNoisy:
        _pausedByFocus = false;
        if (_playing) unawaited(pause());
    }
  }

  /// 插件停下、关掉、卸载：声音马上停，交出播放权
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    coordinator.release(this);
    for (final s in _subs) {
      await s.cancel();
    }
    await _player?.dispose();
    _player = null;
  }
}
