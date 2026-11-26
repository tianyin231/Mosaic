import 'dart:convert';

import 'package:flutter/foundation.dart';

/// 最近预览过的一个文件（只记在这台设备上，不同步，docs/modules/files.md 第 5 节）。
@immutable
class RecentFile {
  const RecentFile({required this.path, required this.openedAtMs});

  final String path;

  /// UTC 毫秒
  final int openedAtMs;

  @override
  bool operator ==(Object other) =>
      other is RecentFile &&
      other.path == path &&
      other.openedAtMs == openedAtMs;

  @override
  int get hashCode => Object.hash(path, openedAtMs);
}

/// 最近文件列表的规则（纯逻辑）：最新的在前，同一个文件只留一条，最多 [maxCount] 条。
abstract final class RecentFiles {
  static const int maxCount = 50;

  static List<RecentFile> add(List<RecentFile> list, String path, int nowMs) =>
      [
        RecentFile(path: path, openedAtMs: nowMs),
        for (final r in list)
          if (r.path != path) r,
      ].take(maxCount).toList();

  static List<RecentFile> remove(List<RecentFile> list, String path) => [
    for (final r in list)
      if (r.path != path) r,
  ];

  /// 存进设置的格式：`[{"path": ..., "openedAt": ...}]`
  static String encode(List<RecentFile> list) => jsonEncode([
    for (final r in list) {'path': r.path, 'openedAt': r.openedAtMs},
  ]);

  /// 读不懂的部分跳过（设置被改坏了也不报错）；顺带去重、截断、按时间排好
  static List<RecentFile> decode(String? json) {
    if (json == null || json.isEmpty) return const [];
    final Object? raw;
    try {
      raw = jsonDecode(json);
    } on FormatException {
      return const [];
    }
    if (raw is! List) return const [];
    final out = <RecentFile>[];
    final seen = <String>{};
    for (final item in raw) {
      if (item is! Map) continue;
      final path = item['path'];
      final at = item['openedAt'];
      if (path is! String || path.isEmpty || at is! int) continue;
      if (seen.add(path)) out.add(RecentFile(path: path, openedAtMs: at));
    }
    out.sort((a, b) => b.openedAtMs.compareTo(a.openedAtMs));
    return out.take(maxCount).toList();
  }
}
