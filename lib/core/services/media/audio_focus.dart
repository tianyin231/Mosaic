import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/log/log.dart';

final _log = appLogger('media.focus');

/// 系统对「谁在出声」的安排（音频焦点，ADR-0011）。
enum AudioFocusEvent {
  /// 别人要出声了（来电、别的 App 开始放）：先暂停
  pause,

  /// 刚才的打断结束了：如果是因为打断才暂停的，可以接着放
  resume,

  /// 短暂的声音（导航播报）：把音量压低
  duck,

  /// 短暂的声音结束了：恢复音量
  unduck,

  /// 耳机拔掉了 / 蓝牙断开了：马上暂停，免得外放
  becomingNoisy,
}

/// 音频焦点（安卓）。其他平台没有这个概念，用 [NoopAudioFocus]。
///
/// 播放器开始出声之前调用 [activate]，并监听 [events]。
abstract interface class AudioFocus {
  Stream<AudioFocusEvent> get events;

  /// 要开始出声了：向系统申请焦点。被拒绝时（比如正在打电话）返回 false，这时不要出声
  Future<bool> activate();
}

class NoopAudioFocus implements AudioFocus {
  const NoopAudioFocus();

  @override
  Stream<AudioFocusEvent> get events => const Stream.empty();

  @override
  Future<bool> activate() async => true;
}

/// 用 audio_session 实现（安卓）。第一次 [activate] 时才去配置，不拖慢启动
class SessionAudioFocus implements AudioFocus {
  // 跟着 App 活到最后，不用关
  // ignore: close_sinks
  final _events = StreamController<AudioFocusEvent>.broadcast();
  Future<AudioSession?>? _session;

  @override
  Stream<AudioFocusEvent> get events => _events.stream;

  Future<AudioSession?> _ensure() => _session ??= () async {
    try {
      final s = await AudioSession.instance;
      await s.configure(const AudioSessionConfiguration.music());
      s.interruptionEventStream.listen((e) {
        _events.add(switch ((e.begin, e.type)) {
          (true, AudioInterruptionType.duck) => AudioFocusEvent.duck,
          (true, _) => AudioFocusEvent.pause,
          (false, AudioInterruptionType.duck) => AudioFocusEvent.unduck,
          (false, AudioInterruptionType.pause) => AudioFocusEvent.resume,
          // 「可能很久」的打断（别的音乐 App 开始放）结束后不自动接着放
          (false, AudioInterruptionType.unknown) => AudioFocusEvent.unduck,
        });
      });
      s.becomingNoisyEventStream.listen(
        (_) => _events.add(AudioFocusEvent.becomingNoisy),
      );
      return s;
    } on Object catch (e, st) {
      _log.warning('音频焦点不可用，照常播放', e, st);
      return null;
    }
  }();

  @override
  Future<bool> activate() async {
    final s = await _ensure();
    if (s == null) return true;
    try {
      return await s.setActive(true);
    } on Object catch (e, st) {
      _log.warning('申请音频焦点失败，照常播放', e, st);
      return true;
    }
  }
}

/// 启动时在 ProviderScope 里覆盖（main.dart → `MediaBackend.start()`）；默认什么都不做。
final audioFocusProvider = Provider<AudioFocus>(
  (ref) => const NoopAudioFocus(),
);
