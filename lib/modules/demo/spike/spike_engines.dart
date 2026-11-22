// P2-1 技术验证（spike）专用，只在 spike/p2-1 分支上，不合并进 main。
import 'dart:async';

import 'package:just_audio/just_audio.dart' as ja;
import 'package:media_kit/media_kit.dart' as mk;

/// 要比较的两个播放引擎
enum SpikeEngineKind { mediaKit, justAudio }

/// 两个引擎包成同一个样子，页面和系统媒体控制只认这个
abstract class SpikeEngine {
  SpikeEngineKind get kind;
  Stream<bool> get playing;
  Stream<Duration> get position;
  Stream<Duration> get duration;
  Stream<void> get completed;
  Stream<String> get errors;

  /// 打开并开始播放
  Future<void> open(String path);
  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration position);
  Future<void> stop();
  Future<void> dispose();

  static SpikeEngine create(SpikeEngineKind kind) => switch (kind) {
    SpikeEngineKind.mediaKit => _MediaKitEngine(),
    SpikeEngineKind.justAudio => _JustAudioEngine(),
  };
}

class _MediaKitEngine implements SpikeEngine {
  final mk.Player _player = mk.Player();

  @override
  SpikeEngineKind get kind => SpikeEngineKind.mediaKit;
  @override
  Stream<bool> get playing => _player.stream.playing;
  @override
  Stream<Duration> get position => _player.stream.position;
  @override
  Stream<Duration> get duration => _player.stream.duration;
  @override
  Stream<void> get completed => _player.stream.completed.where((c) => c);
  @override
  Stream<String> get errors => _player.stream.error;

  @override
  Future<void> open(String path) => _player.open(mk.Media(path));
  @override
  Future<void> play() => _player.play();
  @override
  Future<void> pause() => _player.pause();
  @override
  Future<void> seek(Duration position) => _player.seek(position);
  @override
  Future<void> stop() => _player.stop();
  @override
  Future<void> dispose() => _player.dispose();
}

class _JustAudioEngine implements SpikeEngine {
  final ja.AudioPlayer _player = ja.AudioPlayer();
  final StreamController<String> _errors = StreamController.broadcast();

  @override
  SpikeEngineKind get kind => SpikeEngineKind.justAudio;
  @override
  Stream<bool> get playing => _player.playingStream;
  @override
  Stream<Duration> get position => _player.positionStream;
  @override
  Stream<Duration> get duration =>
      _player.durationStream.where((d) => d != null).cast<Duration>();
  @override
  Stream<void> get completed => _player.processingStateStream.where(
    (s) => s == ja.ProcessingState.completed,
  );
  @override
  Stream<String> get errors => _errors.stream;

  @override
  Future<void> open(String path) async {
    try {
      await _player.setFilePath(path);
    } on Object catch (e) {
      _errors.add('$e');
      rethrow;
    }
    // just_audio 的 play() 要等到停下来才返回，所以不等它
    unawaited(_player.play());
  }

  @override
  Future<void> play() async => unawaited(_player.play());
  @override
  Future<void> pause() => _player.pause();
  @override
  Future<void> seek(Duration position) => _player.seek(position);
  @override
  Future<void> stop() => _player.stop();
  @override
  Future<void> dispose() async {
    await _player.dispose();
    await _errors.close();
  }
}
