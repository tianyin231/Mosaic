import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 一个播放器：打开一个本地文件，播放、暂停、跳转、调音量（P2-3，ADR-0009）。
///
/// 音乐、视频模块都通过它播放，不直接用 media_kit。这样：
/// - 测试里可以换成假的（不真出声，见 `test/helpers/fake_media.dart`）
/// - 以后要换引擎，只改 `core/services/media` 这一层
///
/// 每个模块自己创建、自己 [dispose]（`ref.read(mediaPlayerFactoryProvider)()`）。
/// 「队列、上一首下一首」不在这里，由模块自己管。
abstract interface class MediaPlayer {
  /// 是否正在播放
  Stream<bool> get playing;

  /// 播放位置（播放时大约每 100–200ms 一次）
  Stream<Duration> get position;

  /// 当前文件的总时长（打开后才知道）
  Stream<Duration> get duration;

  /// 是否在缓冲（本地文件一般很快就过去）
  Stream<bool> get buffering;

  /// 当前文件放完了
  Stream<void> get completed;

  /// 出错（文件打不开、格式不支持等）。内容给日志用，界面上显示自己的文案
  Stream<String> get errors;

  bool get isPlaying;
  Duration get currentPosition;
  Duration get currentDuration;

  /// 音量，0（静音）到 1（原始音量）
  double get volume;

  /// 打开本地文件（绝对路径），或者 http / https 网址（脚本插件，ADR-0020）。[play] 为 false 时只加载、不开始放；
  /// [start] 给了就从那个位置开始（恢复上次的进度）
  Future<void> open(String path, {bool play = true, Duration? start});

  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration position);

  /// [value] 超出 0–1 时截到范围内
  Future<void> setVolume(double value);

  /// 单曲循环：放完从头接着放，中间不停顿（白噪音用，ADR-0020）。默认不循环
  Future<void> setLooping(bool value);

  /// 停止并卸下当前文件
  Future<void> stop();

  /// 用完必须调用，释放原生播放器
  Future<void> dispose();
}

/// 创建播放器的函数。
typedef MediaPlayerFactory = MediaPlayer Function();

/// 启动时在 ProviderScope 里覆盖成真正的实现（main.dart → `MediaBackend.start()`），
/// 测试里覆盖成假的。
final mediaPlayerFactoryProvider = Provider<MediaPlayerFactory>(
  (ref) => throw UnimplementedError(
    'mediaPlayerFactoryProvider 需要在 ProviderScope 里覆盖',
  ),
);
