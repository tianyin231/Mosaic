import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 交给系统媒体控制显示的内容（安卓通知栏和锁屏、Windows 媒体卡片）。
@immutable
class MediaInfo {
  const MediaInfo({
    required this.id,
    required this.title,
    this.artist,
    this.album,
    this.duration,
    this.artFile,
  });

  /// 唯一标识（比如文件路径）。同一个 id 系统会当成同一首
  final String id;
  final String title;
  final String? artist;
  final String? album;
  final Duration? duration;

  /// 封面图片文件的本地路径（png / jpg）。系统只认文件，不认内存里的图片
  final String? artFile;

  @override
  bool operator ==(Object other) =>
      other is MediaInfo &&
      other.id == id &&
      other.title == title &&
      other.artist == artist &&
      other.album == album &&
      other.duration == duration &&
      other.artFile == artFile;

  @override
  int get hashCode => Object.hash(id, title, artist, album, duration, artFile);
}

/// 系统发来的操作：通知栏按钮、锁屏、媒体卡片、键盘媒体键、耳机线控。
sealed class MediaCommand {
  const MediaCommand();
}

final class MediaPlay extends MediaCommand {
  const MediaPlay();
}

final class MediaPause extends MediaCommand {
  const MediaPause();
}

final class MediaSkipNext extends MediaCommand {
  const MediaSkipNext();
}

final class MediaSkipPrevious extends MediaCommand {
  const MediaSkipPrevious();
}

/// 用户在通知栏或媒体卡片上拖了进度
final class MediaSeek extends MediaCommand {
  const MediaSeek(this.position);

  final Duration position;
}

/// 用户关掉了通知（安卓）或系统要求停止
final class MediaStop extends MediaCommand {
  const MediaStop();
}

/// 和系统媒体控制打交道（P2-3，ADR-0009）。
///
/// 整个 App 只有一个。谁在放东西，谁就调用 [show] 和 [update]，并监听 [commands]。
/// 现在只有音乐模块用；视频模块（Phase 5）接进来时，要加一个「谁在用」的约定，
/// 免得两个模块抢（见 PROGRESS「已知问题」）。
abstract interface class MediaSession {
  /// 系统发来的操作
  Stream<MediaCommand> get commands;

  /// 显示正在放的内容；传 null 表示没有内容（但通知可能还在，要彻底去掉用 [clear]）
  void show(MediaInfo? info);

  /// 更新播放状态。系统会根据 [position] 和 [playing] 自己往前走进度，
  /// 所以只在播放 / 暂停、跳转、切歌时调用，不用每帧都调
  void update({
    required bool playing,
    required Duration position,
    bool canSkipPrevious = true,
    bool canSkipNext = true,
  });

  /// 不再显示任何东西（通知栏、媒体卡片都去掉）
  void clear();
}

/// 什么都不做的实现：没有系统媒体控制的平台、或者测试里不关心它的时候用。
class NoopMediaSession implements MediaSession {
  const NoopMediaSession();

  @override
  Stream<MediaCommand> get commands => const Stream.empty();

  @override
  void show(MediaInfo? info) {}

  @override
  void update({
    required bool playing,
    required Duration position,
    bool canSkipPrevious = true,
    bool canSkipNext = true,
  }) {}

  @override
  void clear() {}
}

/// 启动时在 ProviderScope 里覆盖成真正的实现（main.dart → `MediaBackend.start()`）。
final mediaSessionProvider = Provider<MediaSession>(
  (ref) => const NoopMediaSession(),
);
