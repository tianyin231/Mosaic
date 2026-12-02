import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import 'package:mosaic/core/log/log.dart';
import 'package:mosaic/core/platform/platform_info.dart';
import 'package:mosaic/core/services/notifications/system_notifications.dart';

final _log = appLogger('notifications');

/// 用 flutter_local_notifications 发系统通知（ADR-0019）。
///
/// **用到时才初始化**：Windows 上初始化要加载一个 DLL、写注册表，不占启动时间。
/// - 安卓：一个「插件通知」频道（用户可以在系统设置里单独关掉）；定时的用精确闹钟（`USE_EXACT_ALARM`），
///   App 关着也会弹，开机后由插件自己重新排上
/// - Windows：通知由系统按时弹，App 关着也会弹。注册表里登记 App 的名字（只写当前用户的）
class LocalSystemNotifications implements SystemNotifications {
  LocalSystemNotifications({
    required this.channelName,
    required this.channelDescription,
  });

  /// 安卓的通知频道名字和说明（系统设置里看得到）
  final String channelName;
  final String channelDescription;

  static const String _channelId = 'plugins';

  /// 通知栏的小图标（`android/app/src/main/res/drawable/ic_stat_mosaic.xml`，正式版靠 `raw/keep.xml` 留住）
  static const String _androidIcon = 'ic_stat_mosaic';

  /// Windows 上 App 的身份。调试版和日常版分开（和数据目录一样，ADR-0012），定下来就不改：
  /// 改了以后旧的身份排好的通知取消不了
  static const String _windowsId = kDebugMode
      ? 'com.mosaic.mosaic.dev'
      : 'com.mosaic.mosaic';
  static const String _windowsName = kDebugMode ? 'Mosaic Dev' : 'Mosaic';

  /// Windows 上「用户点了通知」的回调的 COM 编号（随便生成的，定下来就不改）
  static const String _windowsGuid = kDebugMode
      ? '6da01e99-2bbb-43d2-9ee4-f48d9caa7d15'
      : '64a478c5-4267-415e-b3b9-d2c9e1b4c8f9';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  final StreamController<String> _taps = StreamController.broadcast();
  Future<bool>? _ready;
  final Completer<void> _initialized = Completer();
  bool _launchTaken = false;

  @override
  bool get supported => PlatformInfo.isAndroid || PlatformInfo.isWindows;

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  /// 初始化一次；失败了以后不再试（记日志），发通知都返回 false
  Future<bool> _ensureReady() => _ready ??= _initialize();

  @override
  Future<void> prepare() => _ensureReady();

  @override
  Future<void> get initialized => _initialized.future;

  Future<bool> _initialize() async {
    if (!supported) return false;
    final watch = Stopwatch()..start();
    try {
      final ok = await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings(_androidIcon),
          windows: WindowsInitializationSettings(
            appName: _windowsName,
            appUserModelId: _windowsId,
            guid: _windowsGuid,
          ),
        ),
        onDidReceiveNotificationResponse: (response) {
          final payload = response.payload;
          if (payload != null && payload.isNotEmpty) _taps.add(payload);
        },
      );
      if (ok != true) {
        _log.warning('系统通知初始化没成功');
        return false;
      }
      // Windows 上是同步调用，这段时间界面线程是卡住的
      _log.fine('系统通知初始化好了，用了 ${watch.elapsedMilliseconds} ms');
      _initialized.complete();
      return true;
    } on Object catch (e, s) {
      _log.warning('系统通知初始化失败', e, s);
      return false;
    }
  }

  /// 能不能弹：安卓 13 及以上用户可能没给权限、或者在系统设置里关掉了。Windows 问不到，当作能
  Future<bool> _allowed() async {
    if (!await _ensureReady()) return false;
    final android = _android;
    if (android == null) return true;
    return await android.areNotificationsEnabled() ?? false;
  }

  NotificationDetails _details(SystemNotification n) => NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      channelName,
      channelDescription: channelDescription,
      importance: Importance.high,
      priority: Priority.high,
      category: AndroidNotificationCategory.reminder,
      subText: n.source,
    ),
    windows: WindowsNotificationDetails(subtitle: n.source),
  );

  @override
  Future<bool> show(int id, SystemNotification notification) async {
    if (!await _allowed()) return false;
    try {
      await _plugin.show(
        id: id,
        title: notification.title,
        body: notification.body,
        notificationDetails: _details(notification),
        payload: notification.payload,
      );
      return true;
    } on Object catch (e, s) {
      _log.warning('通知没弹出来', e, s);
      return false;
    }
  }

  @override
  Future<bool> schedule(
    int id,
    SystemNotification notification,
    DateTime at,
  ) async {
    // 系统不让排「过去的时间」，留一点余量
    if (!at.isAfter(DateTime.now().add(const Duration(seconds: 1)))) {
      return show(id, notification);
    }
    if (!await _allowed()) return false;
    try {
      // 只用 UTC：到点的那一刻是确定的，不用带上时区数据库（它有几百 KB）
      await _plugin.zonedSchedule(
        id: id,
        scheduledDate: tz.TZDateTime.from(at.toUtc(), tz.UTC),
        notificationDetails: _details(notification),
        androidScheduleMode: await _scheduleMode(),
        title: notification.title,
        body: notification.body,
        payload: notification.payload,
      );
      return true;
    } on Object catch (e, s) {
      _log.warning('通知没排上', e, s);
      return false;
    }
  }

  /// 安卓 13 及以上装上就有精确闹钟的权限（USE_EXACT_ALARM）；万一没有就退回不精确的（可能晚几分钟）
  Future<AndroidScheduleMode> _scheduleMode() async {
    final exact = await _android?.canScheduleExactNotifications() ?? true;
    if (!exact) _log.info('没有精确闹钟的权限，到点的通知可能晚几分钟');
    return exact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
  }

  @override
  Future<void> cancel(int id) async {
    if (!await _ensureReady()) return;
    try {
      await _plugin.cancel(id: id);
    } on Object catch (e, s) {
      _log.warning('取消通知失败', e, s);
    }
  }

  @override
  Stream<String> get taps => _taps.stream;

  @override
  Future<String?> takeLaunchPayload() async {
    if (_launchTaken || !PlatformInfo.isAndroid) return null;
    _launchTaken = true;
    if (!await _ensureReady()) return null;
    try {
      final details = await _plugin.getNotificationAppLaunchDetails();
      if (details == null || !details.didNotificationLaunchApp) return null;
      final payload = details.notificationResponse?.payload;
      return payload == null || payload.isEmpty ? null : payload;
    } on Object catch (e, s) {
      _log.warning('读不到打开 App 的通知', e, s);
      return null;
    }
  }
}
