import 'package:media_kit/media_kit.dart';

import 'package:mosaic/core/platform/platform_info.dart';
import 'package:mosaic/core/services/media/audio_focus.dart';
import 'package:mosaic/core/services/media/media_kit_player.dart';
import 'package:mosaic/core/services/media/media_player.dart';
import 'package:mosaic/core/services/media/media_session.dart';
import 'package:mosaic/core/services/media/system_media_session.dart';

/// 启动时准备好播放引擎和系统媒体控制（main.dart 里调用一次，ADR-0009）。
///
/// 结果放进 ProviderScope：`mediaPlayerFactoryProvider`、`mediaSessionProvider`、`audioFocusProvider`。
class MediaBackend {
  const MediaBackend._(this.createPlayer, this.session, this.focus);

  /// 不会等系统媒体控制准备好，基本不占启动时间。
  /// 播放器内核（libmpv）等模块第一次创建播放器时才加载。
  static MediaBackend start({required String notificationChannelName}) {
    return MediaBackend._(
      _createPlayer,
      SystemMediaSession.start(
        notificationChannelName: notificationChannelName,
      ),
      // 音频焦点只有安卓有（ADR-0011）
      PlatformInfo.isAndroid ? SessionAudioFocus() : const NoopAudioFocus(),
    );
  }

  // 加载失败（缺少 libmpv）会抛异常，由创建播放器的模块处理（初始化失败页可以重试）
  static MediaPlayer _createPlayer() {
    MediaKit.ensureInitialized();
    return MediaKitPlayer();
  }

  final MediaPlayerFactory createPlayer;
  final MediaSession session;
  final AudioFocus focus;
}
