// 测试用的假对象跟着测试一起结束，不用关
// ignore_for_file: close_sinks

import 'dart:async';

import 'package:mosaic/core/services/media/audio_focus.dart';
import 'package:mosaic/core/services/media/media_player.dart';
import 'package:mosaic/core/services/media/media_session.dart';

/// 不真出声的播放器：记下调用了什么，测试里用 `emit…` 假装播放器发生了变化。
class FakeMediaPlayer implements MediaPlayer {
  final _playing = StreamController<bool>.broadcast(sync: true);
  final _position = StreamController<Duration>.broadcast(sync: true);
  final _duration = StreamController<Duration>.broadcast(sync: true);
  final _buffering = StreamController<bool>.broadcast(sync: true);
  final _completed = StreamController<void>.broadcast(sync: true);
  final _errors = StreamController<String>.broadcast(sync: true);

  /// 调用记录，比如 `['open /a.mp3', 'play', 'seek 0:00:10.000000']`
  final List<String> calls = [];
  String? openedPath;
  bool disposed = false;

  bool _isPlaying = false;
  Duration _pos = Duration.zero;
  Duration _dur = Duration.zero;
  double _volume = 1;

  @override
  Stream<bool> get playing => _playing.stream;
  @override
  Stream<Duration> get position => _position.stream;
  @override
  Stream<Duration> get duration => _duration.stream;
  @override
  Stream<bool> get buffering => _buffering.stream;
  @override
  Stream<void> get completed => _completed.stream;
  @override
  Stream<String> get errors => _errors.stream;

  @override
  bool get isPlaying => _isPlaying;
  @override
  Duration get currentPosition => _pos;
  @override
  Duration get currentDuration => _dur;
  @override
  double get volume => _volume;

  @override
  Future<void> open(String path, {bool play = true, Duration? start}) async {
    calls.add(start == null ? 'open $path' : 'open $path @$start');
    openedPath = path;
    emitPosition(start ?? Duration.zero);
    if (play) emitPlaying(true);
  }

  @override
  Future<void> play() async {
    calls.add('play');
    emitPlaying(true);
  }

  @override
  Future<void> pause() async {
    calls.add('pause');
    emitPlaying(false);
  }

  @override
  Future<void> seek(Duration position) async {
    calls.add('seek $position');
    emitPosition(position);
  }

  @override
  Future<void> setVolume(double value) async {
    calls.add('volume $value');
    _volume = value.clamp(0.0, 1.0);
  }

  /// 单曲循环开着没有
  bool looping = false;

  @override
  Future<void> setLooping(bool value) async {
    calls.add('loop $value');
    looping = value;
  }

  @override
  Future<void> stop() async {
    calls.add('stop');
    emitPlaying(false);
  }

  @override
  Future<void> dispose() async {
    calls.add('dispose');
    disposed = true;
  }

  void emitPlaying(bool v) {
    _isPlaying = v;
    _playing.add(v);
  }

  void emitPosition(Duration v) {
    _pos = v;
    _position.add(v);
  }

  void emitDuration(Duration v) {
    _dur = v;
    _duration.add(v);
  }

  void emitCompleted() => _completed.add(null);
  void emitError(String e) => _errors.add(e);
}

/// 记下交给系统的内容；测试里用 [send] 假装用户按了通知栏、媒体键。
class FakeMediaSession implements MediaSession {
  final _commands = StreamController<MediaCommand>.broadcast(sync: true);

  MediaInfo? shown;
  bool? playing;
  Duration? position;
  int clearCount = 0;

  @override
  Stream<MediaCommand> get commands => _commands.stream;

  void send(MediaCommand c) => _commands.add(c);

  @override
  void show(MediaInfo? info) => shown = info;

  @override
  void update({
    required bool playing,
    required Duration position,
    bool canSkipPrevious = true,
    bool canSkipNext = true,
  }) {
    this.playing = playing;
    this.position = position;
  }

  @override
  void clear() {
    clearCount++;
    shown = null;
  }
}

/// 假的音频焦点：[send] 假装系统发来事件；[allow] 为 false 时拒绝出声（比如正在打电话）。
class FakeAudioFocus implements AudioFocus {
  final _events = StreamController<AudioFocusEvent>.broadcast(sync: true);
  bool allow = true;
  int activations = 0;

  @override
  Stream<AudioFocusEvent> get events => _events.stream;

  void send(AudioFocusEvent e) => _events.add(e);

  @override
  Future<bool> activate() async {
    activations++;
    return allow;
  }
}
