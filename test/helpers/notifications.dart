import 'dart:async';

import 'package:mosaic/core/services/notifications/system_notifications.dart';

/// 假的系统通知：记下弹了什么、排了什么。
///
/// 照 Windows 的样子：同一个编号排两次，两条都在（所以调用的人要先取消）
class FakeSystemNotifications implements SystemNotifications {
  /// false：系统里关掉了 Mosaic 的通知
  bool enabled = true;

  /// 调过 [prepare]
  bool prepared = false;

  /// 弹出来的（编号 → 通知）。[cancel] 会收回
  final Map<int, SystemNotification> shown = {};

  /// 排着的
  final List<(int id, SystemNotification notification, DateTime at)> scheduled =
      [];

  final List<int> cancelled = [];

  /// App 是点这条通知打开的
  String? launchPayload;

  final StreamController<String> _taps = StreamController.broadcast();

  /// 模拟用户点了通知
  void tap(String payload) => _taps.add(payload);

  @override
  bool get supported => true;

  final Completer<void> _initialized = Completer();

  @override
  Future<void> prepare() async {
    prepared = true;
    if (!_initialized.isCompleted) _initialized.complete();
  }

  @override
  Future<void> get initialized => _initialized.future;

  @override
  Future<bool> show(int id, SystemNotification notification) async {
    if (!enabled) return false;
    shown[id] = notification;
    return true;
  }

  @override
  Future<bool> schedule(
    int id,
    SystemNotification notification,
    DateTime at,
  ) async {
    if (!enabled) return false;
    scheduled.add((id, notification, at));
    return true;
  }

  @override
  Future<void> cancel(int id) async {
    cancelled.add(id);
    shown.remove(id);
    scheduled.removeWhere((s) => s.$1 == id);
  }

  @override
  Stream<String> get taps => _taps.stream;

  @override
  Future<String?> takeLaunchPayload() async {
    final payload = launchPayload;
    launchPayload = null;
    return payload;
  }
}
