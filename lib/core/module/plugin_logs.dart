import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 一条日志有多严重
enum PluginLogLevel {
  /// `console.log`、`mosaic.log`，装上、重新启动这类记录
  info,

  /// 没出错但要注意的（比如联网失败）
  warning,

  /// 脚本出错、没权限、被停下
  error,
}

@immutable
class PluginLogEntry {
  const PluginLogEntry({
    required this.time,
    required this.level,
    required this.message,
  });

  final DateTime time;
  final PluginLogLevel level;
  final String message;
}

/// 脚本插件的调试日志（P4-5a）：写插件的人看 `console.log` 和出过的错。
///
/// - 每个插件最近 [maxEntries] 条，**只在内存里**，App 关掉就没了
/// - 正式版也记（App 自己的日志在正式版里只记警告以上，不显示）
/// - 实现在 `app/plugins/` 里往这里写；插件管理页（设置模块）从这里读
class PluginLogBook extends ChangeNotifier {
  PluginLogBook({DateTime Function()? now}) : _now = now ?? DateTime.now;

  final DateTime Function() _now;

  static const int maxEntries = 300;

  /// 一条最长多少字，太长的截掉（插件可能把一大段数据 log 出来）
  static const int maxMessageLength = 2000;

  final Map<String, ListQueue<PluginLogEntry>> _logs = {};

  /// [id] 的日志，旧的在前
  List<PluginLogEntry> entries(String id) =>
      List.unmodifiable(_logs[id] ?? const <PluginLogEntry>[]);

  void add(String id, PluginLogLevel level, String message) {
    final text = message.length > maxMessageLength
        ? '${message.substring(0, maxMessageLength)}…'
        : message;
    final log = _logs.putIfAbsent(id, ListQueue.new);
    log.add(PluginLogEntry(time: _now(), level: level, message: text));
    while (log.length > maxEntries) {
      log.removeFirst();
    }
    notifyListeners();
  }

  void clear(String id) {
    if (_logs.remove(id) != null) notifyListeners();
  }
}

/// 整个 App 一个
final pluginLogBookProvider = Provider<PluginLogBook>((ref) {
  final book = PluginLogBook();
  ref.onDispose(book.dispose);
  return book;
});

/// 把日志变成可以复制、贴给别人（或 AI）看的文字，一行一条
String formatPluginLogs(Iterable<PluginLogEntry> entries) => [
  for (final e in entries)
    '${formatPluginLogTime(e.time)} [${e.level.name}] ${e.message}',
].join('\n');

/// 时:分:秒.毫秒
String formatPluginLogTime(DateTime t) {
  String two(int n) => n.toString().padLeft(2, '0');
  final ms = t.millisecond.toString().padLeft(3, '0');
  return '${two(t.hour)}:${two(t.minute)}:${two(t.second)}.$ms';
}
