import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

import 'package:mosaic/core/platform/platform_info.dart';

/// 发通知的权限（安卓 13 及以上要申请，P2-10）。拒绝了也能用，只是通知栏、锁屏上没有播放控制。
/// 其他平台什么都不做。
abstract interface class NotificationAccessService {
  /// 还没有权限时弹系统的申请框；返回有没有权限
  Future<bool> request();
}

/// 测试里覆盖成假的。
final notificationAccessProvider = Provider<NotificationAccessService>(
  (ref) => const PlatformNotificationAccess(),
);

class PlatformNotificationAccess implements NotificationAccessService {
  const PlatformNotificationAccess();

  @override
  Future<bool> request() async {
    if (!PlatformInfo.isAndroid) return true;
    // 安卓 12 及以下不需要申请，直接返回已授权
    final status = await Permission.notification.request();
    return status.isGranted || status.isLimited;
  }
}
