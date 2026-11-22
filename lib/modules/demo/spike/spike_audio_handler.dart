// P2-1 技术验证（spike）专用，只在 spike/p2-1 分支上，不合并进 main。
import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:media_kit/media_kit.dart';

import 'package:mosaic/core/log/log.dart';
import 'package:mosaic/modules/demo/spike/spike_engines.dart';
import 'package:mosaic/modules/demo/spike/spike_metadata.dart';

final _log = appLogger('spike.audio');

/// 启动时调用：初始化 media_kit，注册系统媒体控制（安卓通知栏/锁屏、Windows 媒体浮窗）
Future<void> initAudioSpikeImpl() async {
  try {
    MediaKit.ensureInitialized();
  } on Object catch (e, s) {
    _log.severe('media_kit 初始化失败', e, s);
    SpikeAudio.initError = 'media_kit 初始化失败：$e';
  }
  try {
    SpikeAudio.handler = await AudioService.init(
      builder: SpikeAudioHandler.new,
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'com.mosaic.mosaic.channel.audio',
        androidNotificationChannelName: '音乐播放',
      ),
    );
  } on Object catch (e, s) {
    _log.severe('audio_service 初始化失败', e, s);
    SpikeAudio.initError =
        '${SpikeAudio.initError ?? ''}\naudio_service 初始化失败：$e';
  }
}

abstract final class SpikeAudio {
  static SpikeAudioHandler? handler;
  static String? initError;
}

/// 系统媒体控制和页面共用的播放器：内部可以换引擎，方便对比
class SpikeAudioHandler extends BaseAudioHandler with SeekHandler {
  SpikeEngine? _engine;
  final List<StreamSubscription<Object?>> _subs = [];

  SpikeEngineKind kind = SpikeEngineKind.mediaKit;
  List<SpikeTags> tracks = const [];
  int index = -1;

  Duration _position = Duration.zero;
  bool _playing = false;
  Stopwatch? _openWatch;

  // 播放器跟着 App 活到最后，不用关
  // ignore: close_sinks
  final StreamController<Duration> _positionCtl = StreamController.broadcast();
  // ignore: close_sinks
  final StreamController<Duration> _durationCtl = StreamController.broadcast();

  /// 当前位置（页面的进度条用）
  Stream<Duration> get position => _positionCtl.stream;
  Stream<Duration> get duration => _durationCtl.stream;

  /// 最近一次出错
  final ValueNotifier<String?> lastError = ValueNotifier(null);

  /// 从「打开文件」到「真正开始播放」用了多少毫秒
  final ValueNotifier<int?> openMs = ValueNotifier(null);

  SpikeTags? get current =>
      index >= 0 && index < tracks.length ? tracks[index] : null;

  Future<void> useEngine(SpikeEngineKind k) async {
    if (k == kind && _engine != null) return;
    final resumeAt = _position;
    await _disposeEngine();
    kind = k;
    if (current != null) {
      await _openCurrent();
      if (resumeAt > Duration.zero) await seek(resumeAt);
    }
  }

  Future<void> setTracks(List<SpikeTags> list, int start) async {
    tracks = list;
    index = start;
    await _openCurrent();
  }

  Future<void> playAt(int i) async {
    if (i < 0 || i >= tracks.length) return;
    index = i;
    await _openCurrent();
  }

  Future<void> _openCurrent() async {
    final t = current;
    if (t == null) return;
    final engine = _engine ??= _createEngine();
    lastError.value = null;
    openMs.value = null;
    _position = Duration.zero;
    mediaItem.add(
      MediaItem(
        id: t.path,
        title: t.title ?? t.path.split(Platform.pathSeparator).last,
        artist: t.artist,
        album: t.album,
        duration: t.duration,
        artUri: await _coverUri(t),
      ),
    );
    _openWatch = Stopwatch()..start();
    try {
      await engine.open(t.path);
    } on Object catch (e, s) {
      _log.warning('打开失败：${t.path}', e, s);
      lastError.value = '打开失败：$e';
    }
    _broadcast();
  }

  SpikeEngine _createEngine() {
    final e = SpikeEngine.create(kind);
    _subs
      ..add(
        e.playing.listen((p) {
          _playing = p;
          if (p && _openWatch != null) {
            openMs.value = _openWatch!.elapsedMilliseconds;
            _openWatch = null;
          }
          _broadcast();
        }),
      )
      ..add(
        e.position.listen((p) {
          _position = p;
          _positionCtl.add(p);
        }),
      )
      ..add(e.duration.listen(_durationCtl.add))
      ..add(e.completed.listen((_) => unawaited(skipToNext())))
      ..add(
        e.errors.listen((msg) {
          _log.warning('播放出错：$msg');
          lastError.value = msg;
        }),
      );
    return e;
  }

  Future<void> _disposeEngine() async {
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
    await _engine?.dispose();
    _engine = null;
    _playing = false;
  }

  /// 封面写成临时文件，交给系统媒体控制显示
  Future<Uri?> _coverUri(SpikeTags t) async {
    final bytes = t.cover;
    if (bytes == null) return null;
    final file = File(
      '${Directory.systemTemp.path}${Platform.pathSeparator}mosaic_spike_cover_${t.path.hashCode}.img',
    );
    await file.writeAsBytes(bytes, flush: true);
    return file.uri;
  }

  void _broadcast() {
    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          MediaControl.skipToPrevious,
          if (_playing) MediaControl.pause else MediaControl.play,
          MediaControl.skipToNext,
        ],
        systemActions: const {MediaAction.seek},
        androidCompactActionIndices: const [0, 1, 2],
        processingState: current == null
            ? AudioProcessingState.idle
            : AudioProcessingState.ready,
        playing: _playing,
        updatePosition: _position,
        queueIndex: index < 0 ? null : index,
      ),
    );
  }

  @override
  Future<void> play() async => _engine?.play();

  @override
  Future<void> pause() async => _engine?.pause();

  @override
  Future<void> seek(Duration position) async {
    await _engine?.seek(position);
    _position = position;
    _broadcast();
  }

  @override
  Future<void> skipToNext() async {
    if (tracks.isEmpty) return;
    await playAt((index + 1) % tracks.length);
  }

  @override
  Future<void> skipToPrevious() async {
    if (tracks.isEmpty) return;
    await playAt((index - 1 + tracks.length) % tracks.length);
  }

  @override
  Future<void> stop() async {
    await _engine?.stop();
    _playing = false;
    _broadcast();
    await super.stop();
  }
}
