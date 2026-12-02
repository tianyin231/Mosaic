import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/app/plugins/installed_plugins.dart';
import 'package:mosaic/app/router.dart';
import 'package:mosaic/core/log/log.dart';
import 'package:mosaic/core/module/module_layout.dart';
import 'package:mosaic/core/module/module_registry.dart';
import 'package:mosaic/core/module/plugin_info.dart';
import 'package:mosaic/core/platform/window/desktop_window.dart';
import 'package:mosaic/core/services/notifications/system_notifications.dart';
import 'package:mosaic/core/services/settings/settings.dart';

final _log = appLogger('plugins');

/// 插件发通知的结果
enum PluginNotifyResult {
  /// 弹出来了、排上了
  sent,

  /// 系统里关掉了 Mosaic 的通知（或者这个平台不能发）
  off,

  /// 排着的太多了（[PluginNotifications.maxScheduled]）
  tooMany,

  /// 发得太频繁
  tooFrequent,
}

/// 插件的通知被点了时交回来的数据
String pluginNotificationPayload(String pluginId) => '$_payloadPrefix$pluginId';

/// 从通知的数据里取出插件 id；不是插件的通知时是 null
String? pluginIdFromPayload(String payload) =>
    payload.startsWith(_payloadPrefix)
    ? payload.substring(_payloadPrefix.length)
    : null;

const String _payloadPrefix = 'plugin:';

/// 插件起的一个通知名字 ↔ 系统的通知编号
class _Entry {
  _Entry({
    required this.id,
    required this.plugin,
    required this.key,
    required this.used,
  });

  final int id;
  final String plugin;
  final String key;

  /// 排到什么时候（毫秒）；马上弹的、取消了的是 null
  int? at;

  /// 上次用的时间（毫秒）：名字太多时先丢掉最久没用的
  int used;

  bool pendingAt(int now) => (at ?? 0) > now;

  Map<String, Object?> toJson() => {
    'id': id,
    'plugin': plugin,
    'key': key,
    'at': ?at,
    'used': used,
  };

  static _Entry? fromJson(Object? json) {
    if (json is! Map<String, Object?>) return null;
    final Object? id = json['id'];
    final Object? plugin = json['plugin'];
    final Object? key = json['key'];
    final Object? at = json['at'];
    final Object? used = json['used'];
    if (id is! int || plugin is! String || key is! String || used is! int) {
      return null;
    }
    return _Entry(id: id, plugin: plugin, key: key, used: used)
      ..at = at is int ? at : null;
  }
}

/// 脚本插件的系统通知（P4-4c-1，ADR-0019）。
///
/// 插件用自己起的名字（`mosaic.notify` 的 `id`）称呼通知，这里换成系统的数字编号，
/// 记在设置里（`shell.pluginNotifications`）：App 重启以后还能替换、取消，插件卸载、关掉时能全部取消。
/// 编号是这里分的，插件只知道自己起的名字，**碰不到别的插件的通知**。
///
/// 限制：每个插件最多 [maxScheduled] 条排着的；马上弹的每分钟最多 [maxShownPerMinute] 条；
/// 排的每分钟最多 [maxSchedulesPerMinute] 次（写错了一直在排的插件）
class PluginNotifications {
  PluginNotifications({
    required this.system,
    required this.settings,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final SystemNotifications system;

  /// 外壳的设置（`shell`）
  final ScopedSettings settings;
  final DateTime Function() _now;

  static const String settingsKey = 'pluginNotifications';

  static const int maxScheduled = 8;
  static const int maxShownPerMinute = 5;
  static const int maxSchedulesPerMinute = 30;

  /// 每个插件最多记住几个名字。超过了丢掉最久没用的（排着的不会丢）
  static const int maxKeys = 16;

  /// 比这还近的「到点」当作马上弹
  static const Duration _soon = Duration(seconds: 1);
  static const Duration _minute = Duration(minutes: 1);

  /// 编号用到这里后从头再来（安卓的通知编号是 32 位整数）
  static const int _lastId = 0x7fffffff;

  List<_Entry>? _entries;
  int _next = SystemNotifications.firstFreeId;

  /// 最近一分钟里弹过、排过的时间，按插件
  final Map<String, List<DateTime>> _shown = {};
  final Map<String, List<DateTime>> _scheduled = {};

  /// 一个一个做：插件连着发、取消时，不会两个同时改记录
  Future<void> _queue = Future.value();

  /// 马上弹（[at] 为 null 或者已经到了），或者排到 [at] 由系统弹出来。
  /// 同一个插件的同一个 [key] 只有一条：新的换掉旧的（还没到点的旧的先取消）
  Future<PluginNotifyResult> send(
    String plugin, {
    required String key,
    required SystemNotification notification,
    DateTime? at,
  }) => _serial(() async {
    final now = _now();
    final nowMs = now.millisecondsSinceEpoch;
    final when = at != null && at.isAfter(now.add(_soon)) ? at : null;
    final calls = (when != null ? _scheduled : _shown).putIfAbsent(
      plugin,
      () => [],
    )..removeWhere((t) => now.difference(t) >= _minute);
    final limit = when != null ? maxSchedulesPerMinute : maxShownPerMinute;
    if (calls.length >= limit) {
      return PluginNotifyResult.tooFrequent;
    }
    final entries = _load();
    var entry = _find(plugin, key);
    if (when != null) {
      final pending = entries
          .where((e) => e.plugin == plugin && e != entry && e.pendingAt(nowMs))
          .length;
      if (pending >= maxScheduled) return PluginNotifyResult.tooMany;
    }
    calls.add(now);
    if (entry == null) {
      entry = _Entry(id: _allocate(), plugin: plugin, key: key, used: nowMs);
      entries.add(entry);
      _forgetOld(plugin, nowMs);
    } else if (entry.pendingAt(nowMs)) {
      // Windows 上同一个编号再排一次不会换掉前一次，两条都会弹
      await system.cancel(entry.id);
    }
    entry
      ..used = nowMs
      ..at = null;
    final ok = when != null
        ? await system.schedule(entry.id, notification, when)
        : await system.show(entry.id, notification);
    if (ok && when != null) entry.at = when.millisecondsSinceEpoch;
    await _save();
    return ok ? PluginNotifyResult.sent : PluginNotifyResult.off;
  });

  /// 取消一条（还没到点的不弹了，已经弹出来的收回）。没有这一条时什么都不做
  Future<void> cancel(String plugin, String key) => _serial(() async {
    final entry = _find(plugin, key);
    if (entry == null) return;
    await system.cancel(entry.id);
    if (entry.at != null) {
      entry.at = null;
      await _save();
    }
  });

  /// 插件卸载、关掉了：它的通知全部取消，记录也删掉
  Future<void> cancelAll(String plugin) => _serial(() async {
    final mine = [
      for (final e in _load())
        if (e.plugin == plugin) e,
    ];
    _shown.remove(plugin);
    _scheduled.remove(plugin);
    if (mine.isEmpty) return;
    for (final e in mine) {
      await system.cancel(e.id);
    }
    _entries!.removeWhere((e) => e.plugin == plugin);
    await _save();
    _log.info('取消了插件 $plugin 的通知（${mine.length} 条）');
  });

  /// 还没到点的有几条
  int pendingCount(String plugin) {
    final now = _now().millisecondsSinceEpoch;
    return _load().where((e) => e.plugin == plugin && e.pendingAt(now)).length;
  }

  /// 启动后调用一次：不在 [keep] 里的插件（卸载了、关掉了、不再要通知权限）留下的通知全部取消；
  /// 还有记录的话让系统那边先准备好，用户点了通知才收得到
  Future<void> startUp(Set<String> keep) async {
    final gone = {
      for (final e in _load())
        if (!keep.contains(e.plugin)) e.plugin,
    };
    for (final plugin in gone) {
      await cancelAll(plugin);
    }
    if (_load().isNotEmpty) await system.prepare();
  }

  _Entry? _find(String plugin, String key) {
    for (final e in _load()) {
      if (e.plugin == plugin && e.key == key) return e;
    }
    return null;
  }

  /// 名字太多时丢掉最久没用的（排着的不丢：排着的最多 [maxScheduled] 条，比 [maxKeys] 少）
  void _forgetOld(String plugin, int now) {
    final entries = _entries!;
    while (entries.where((e) => e.plugin == plugin).length > maxKeys) {
      _Entry? oldest;
      for (final e in entries) {
        if (e.plugin != plugin || e.pendingAt(now)) continue;
        if (oldest == null || e.used < oldest.used) oldest = e;
      }
      if (oldest == null) return;
      entries.remove(oldest);
    }
  }

  int _allocate() {
    final taken = {for (final e in _load()) e.id};
    var id = _next;
    while (taken.contains(id)) {
      id = id >= _lastId ? SystemNotifications.firstFreeId : id + 1;
    }
    _next = id >= _lastId ? SystemNotifications.firstFreeId : id + 1;
    return id;
  }

  List<_Entry> _load() {
    final loaded = _entries;
    if (loaded != null) return loaded;
    final entries = <_Entry>[];
    final text = settings.getString(settingsKey);
    if (text != null) {
      try {
        final Object? json = jsonDecode(text);
        if (json is Map<String, Object?>) {
          final Object? next = json['next'];
          if (next is int && next >= SystemNotifications.firstFreeId) {
            _next = next;
          }
          final Object? items = json['items'];
          if (items is List<Object?>) {
            entries.addAll(items.map(_Entry.fromJson).nonNulls);
          }
        }
      } on FormatException catch (e) {
        _log.warning('插件通知的记录读不出来，当作没有：$e');
      }
    }
    return _entries = entries;
  }

  Future<void> _save() => settings.setString(
    settingsKey,
    jsonEncode({
      'next': _next,
      'items': [for (final e in _load()) e.toJson()],
    }),
  );

  Future<T> _serial<T>(Future<T> Function() action) {
    final result = _queue.then((_) => action());
    // 排在后面的不受影响，但错误不能悄悄没了（AGENTS「排队的 Future」）
    _queue = result.then(
      (_) {},
      onError: (Object e, StackTrace s) => _log.warning('插件通知出错', e, s),
    );
    return result;
  }
}

/// 插件通知的记录和限制。PluginServices 用它，所以**不能**依赖模块注册表（会循环依赖）
final pluginNotificationsProvider = Provider<PluginNotifications>(
  (ref) => PluginNotifications(
    system: ref.watch(systemNotificationsProvider),
    settings: ref.watch(settingsServiceProvider).scope('shell'),
  ),
);

/// 启动以后接上（MosaicApp 在第一帧之后调 [PluginNotificationHost.start]）：
/// 插件被关掉时取消它的通知；用户点了通知时打开那个插件。
///
/// 和 [pluginNotificationsProvider] 分开放：这里要看模块开关和注册表
final pluginNotificationHostProvider = Provider<PluginNotificationHost>((ref) {
  final host = PluginNotificationHost._(ref);
  ref.listen(moduleLayoutProvider, host._layoutChanged);
  final taps = ref.watch(systemNotificationsProvider).taps.listen(host.open);
  ref.onDispose(taps.cancel);
  return host;
});

class PluginNotificationHost {
  PluginNotificationHost._(this._ref);

  final Ref _ref;
  bool _started = false;

  PluginNotifications get _notifications =>
      _ref.read(pluginNotificationsProvider);

  /// 清理已经不该有通知的插件留下的；App 是点通知打开的（安卓）就打开那个插件
  Future<void> start() async {
    if (_started) return;
    _started = true;
    final layout = _ref.read(moduleLayoutProvider);
    await _notifications.startUp({
      for (final m in _ref.read(installedPluginsProvider))
        if (layout.isEnabled(m.id) &&
            m.manifest.permissions.contains(PluginPermission.notification))
          m.id,
    });
    final launch = await _ref
        .read(systemNotificationsProvider)
        .takeLaunchPayload();
    if (launch != null) open(launch);
  }

  void _layoutChanged(ModuleLayout? previous, ModuleLayout next) {
    for (final id in next.disabled) {
      if (!(previous?.disabled.contains(id) ?? false)) {
        unawaited(_notifications.cancelAll(id));
      }
    }
  }

  /// 用户点了通知：窗口拿到前面来；发通知的插件还在、开着、有页面的话打开它
  void open(String payload) {
    unawaited(_ref.read(desktopWindowProvider)?.bringToFront());
    final id = pluginIdFromPayload(payload);
    if (id == null) return;
    final module = _ref.read(moduleRegistryProvider).byId(id);
    if (module == null ||
        module.routes.isEmpty ||
        !_ref.read(moduleLayoutProvider).isEnabled(id)) {
      return;
    }
    _ref.read(routerProvider).go('/$id');
  }
}
