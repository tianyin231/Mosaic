import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

import 'package:mosaic/core/platform/platform_info.dart';

/// 能不能读手机里的音频文件。
enum AudioAccess {
  granted,

  /// 用户拒绝了，下次还可以再问
  denied,

  /// 用户选了「不再询问」，只能去系统设置里打开
  permanentlyDenied,
}

/// 读取音频文件的权限（P2-4，ADR-0010）。只有安卓需要申请，其他平台直接返回 granted。
abstract interface class AudioAccessService {
  /// 还没有权限时弹系统的申请框
  Future<AudioAccess> request();

  /// 打开系统里这个 App 的设置页（用户之前选了「不再询问」时用）
  Future<bool> openSettings();
}

/// 测试里覆盖成假的。
final audioAccessProvider = Provider<AudioAccessService>(
  (ref) => const PlatformAudioAccess(),
);

class PlatformAudioAccess implements AudioAccessService {
  const PlatformAudioAccess();

  @override
  Future<AudioAccess> request() async {
    if (!PlatformInfo.isAndroid) return AudioAccess.granted;
    // 安卓 13 及以上是 READ_MEDIA_AUDIO（Permission.audio），12 及以下是 READ_EXTERNAL_STORAGE（Permission.storage）。
    // 两个一起申请：在不适用的系统版本上，另一个会直接返回拒绝，不会弹框
    final result = await [Permission.audio, Permission.storage].request();
    final statuses = result.values;
    if (statuses.any((s) => s.isGranted || s.isLimited)) {
      return AudioAccess.granted;
    }
    if (statuses.any((s) => s.isPermanentlyDenied)) {
      return AudioAccess.permanentlyDenied;
    }
    return AudioAccess.denied;
  }

  @override
  Future<bool> openSettings() => openAppSettings();
}
