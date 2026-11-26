import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

import 'package:mosaic/core/platform/platform_info.dart';

/// 能不能按路径读手机存储里的所有文件。
enum StorageAccess {
  granted,

  /// 还没打开（安卓 11 起要用户在系统设置里手动打开「所有文件访问权限」）
  denied,

  /// 安卓 10 及以下：用户选了「不再询问」，只能去系统设置里打开
  permanentlyDenied,
}

/// 文件模块浏览手机存储要的权限（P3-3，ADR-0013）。只有安卓需要，其他平台直接返回 granted。
///
/// - 安卓 11 及以上：「所有文件访问权限」（MANAGE_EXTERNAL_STORAGE），申请时跳到系统设置的开关页
/// - 安卓 10 及以下：没有这个权限（permission_handler 返回 restricted），改用读存储权限
abstract interface class StorageAccessService {
  /// 现在有没有权限（不弹框）
  Future<StorageAccess> status();

  /// 还没有权限时去申请；返回申请之后的状态
  Future<StorageAccess> request();

  /// 打开系统里这个 App 的设置页
  Future<bool> openSettings();
}

/// 测试里覆盖成假的。
final storageAccessProvider = Provider<StorageAccessService>(
  (ref) => const PlatformStorageAccess(),
);

class PlatformStorageAccess implements StorageAccessService {
  const PlatformStorageAccess();

  @override
  Future<StorageAccess> status() async {
    if (!PlatformInfo.isAndroid) return StorageAccess.granted;
    final manage = await Permission.manageExternalStorage.status;
    if (!manage.isRestricted) return _of(manage);
    return _of(await Permission.storage.status);
  }

  @override
  Future<StorageAccess> request() async {
    if (!PlatformInfo.isAndroid) return StorageAccess.granted;
    final manage = await Permission.manageExternalStorage.request();
    if (!manage.isRestricted) return _of(manage);
    return _of(await Permission.storage.request());
  }

  @override
  Future<bool> openSettings() => openAppSettings();

  static StorageAccess _of(PermissionStatus s) {
    if (s.isGranted || s.isLimited) return StorageAccess.granted;
    if (s.isPermanentlyDenied) return StorageAccess.permanentlyDenied;
    return StorageAccess.denied;
  }
}
