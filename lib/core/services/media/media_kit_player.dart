import 'package:media_kit/media_kit.dart';

import 'package:mosaic/core/services/media/media_player.dart';

/// 用 media_kit（libmpv）实现的播放器（ADR-0009）。
///
/// 只能在真机上跑（要有 libmpv），AI 端的测试用假的播放器，所以这一层尽量薄。
class MediaKitPlayer implements MediaPlayer {
  MediaKitPlayer() : _player = Player();

  final Player _player;

  @override
  Stream<bool> get playing => _player.stream.playing;

  @override
  Stream<Duration> get position => _player.stream.position;

  @override
  Stream<Duration> get duration => _player.stream.duration;

  @override
  Stream<bool> get buffering => _player.stream.buffering;

  // media_kit 在开始新文件时也会发一次 false，只要 true
  @override
  Stream<void> get completed =>
      _player.stream.completed.where((done) => done).map((_) {});

  @override
  Stream<String> get errors => _player.stream.error;

  @override
  bool get isPlaying => _player.state.playing;

  @override
  Duration get currentPosition => _player.state.position;

  @override
  Duration get currentDuration => _player.state.duration;

  // media_kit 的音量是 0–100
  @override
  double get volume => _player.state.volume / 100;

  @override
  Future<void> open(String path, {bool play = true, Duration? start}) =>
      _player.open(Media(path, start: start), play: play);

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> setVolume(double value) =>
      _player.setVolume(value.clamp(0.0, 1.0) * 100);

  // PlaylistMode.single 是 mpv 的 loop-file：无缝循环当前文件
  @override
  Future<void> setLooping(bool value) =>
      _player.setPlaylistMode(value ? PlaylistMode.single : PlaylistMode.none);

  @override
  Future<void> stop() => _player.stop();

  @override
  Future<void> dispose() => _player.dispose();
}
