import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 一条系统通知（通知栏 / Windows 右下角弹出来的那种）
@immutable
class SystemNotification {
  const SystemNotification({
    required this.title,
    this.body = '',
    this.source,
    this.payload,
  });

  final String title;
  final String body;

  /// 谁发的（插件的名字），显示在通知上：安卓在顶上 App 名字旁边，Windows 在正文下面
  final String? source;

  /// 用户点了这条通知时交回给 App 的数据（比如插件 id），见 [SystemNotifications.taps]
  final String? payload;
}

/// 系统通知（P4-4c-1，ADR-0019）。现在只有安卓和 Windows 能发，别的平台 [supported] 是 false。
///
/// [id] 由调用的人分配，同一个 id 再发会替换前一条。
/// **安卓上通知 id 和音乐的媒体通知在同一个范围里**，调用的人要避开小的数字（插件从 [firstFreeId] 开始用）
abstract interface class SystemNotifications {
  /// 小于这个数的 id 留给 App 自己（audio_service 的媒体通知之类）
  static const int firstFreeId = 100000;

  /// 这个平台能不能发
  bool get supported;

  /// 先准备好（不然发第一条时才准备）。还有排着的通知时，启动后调一次：
  /// Windows 上 App 要先登记好，用户点了通知才收得到 [taps]
  Future<void> prepare();

  /// 第一次准备好以后完成（[prepare]，或者第一次发通知时）。准备失败、不支持的平台永远不完成
  Future<void> get initialized;

  /// 马上弹。返回 false：系统里关掉了 Mosaic 的通知、或者不支持
  Future<bool> show(int id, SystemNotification notification);

  /// 到 [at] 时由**系统**弹出来：App 在后台、关掉了也会弹（安卓被省电策略杀掉的除外）。
  /// [at] 已经过了就马上弹。返回 false 同 [show]
  Future<bool> schedule(int id, SystemNotification notification, DateTime at);

  /// 取消还没到点的；已经弹出来的也收回（Windows 上收不回，ADR-0019）
  Future<void> cancel(int id);

  /// 用户点了通知（App 开着的时候）：那条通知的 [SystemNotification.payload]
  Stream<String> get taps;

  /// App 是用户点通知打开的（之前没在运行）：那条通知的 payload。只有安卓有，只能取一次
  Future<String?> takeLaunchPayload();
}

/// 启动时覆盖成真正的实现（main.dart）；测试里换成假的
final systemNotificationsProvider = Provider<SystemNotifications>(
  (ref) => const UnsupportedSystemNotifications(),
);

/// 不能发通知的平台
class UnsupportedSystemNotifications implements SystemNotifications {
  const UnsupportedSystemNotifications();

  @override
  bool get supported => false;

  @override
  Future<void> prepare() async {}

  @override
  Future<void> get initialized => Completer<void>().future;

  @override
  Future<bool> show(int id, SystemNotification notification) async => false;

  @override
  Future<bool> schedule(
    int id,
    SystemNotification notification,
    DateTime at,
  ) async => false;

  @override
  Future<void> cancel(int id) async {}

  @override
  Stream<String> get taps => const Stream.empty();

  @override
  Future<String?> takeLaunchPayload() async => null;
}
