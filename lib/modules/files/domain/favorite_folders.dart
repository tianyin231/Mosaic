import 'dart:convert';

import 'package:flutter/foundation.dart';

/// 收藏的文件夹（只记在这台设备上，不同步）。[name] 是显示的名字，默认是文件夹名。
@immutable
class FavoriteFolder {
  const FavoriteFolder({required this.path, required this.name});

  final String path;
  final String name;

  @override
  bool operator ==(Object other) =>
      other is FavoriteFolder && other.path == path && other.name == name;

  @override
  int get hashCode => Object.hash(path, name);
}

/// 收藏列表的规则（纯逻辑）：按用户排的顺序，同一个路径只有一条。
abstract final class FavoriteFolders {
  /// 加到最后；已经有了就不动
  static List<FavoriteFolder> add(
    List<FavoriteFolder> list,
    FavoriteFolder folder,
  ) => list.any((f) => f.path == folder.path) ? list : [...list, folder];

  static List<FavoriteFolder> remove(List<FavoriteFolder> list, String path) =>
      [
        for (final f in list)
          if (f.path != path) f,
      ];

  /// 拖动排序：[newIndex] 已经扣掉了被拿走的那一项（和 ReorderableList 的 onReorderItem 一样）
  static List<FavoriteFolder> move(
    List<FavoriteFolder> list,
    int oldIndex,
    int newIndex,
  ) {
    final out = [...list];
    final item = out.removeAt(oldIndex);
    out.insert(newIndex.clamp(0, out.length), item);
    return out;
  }

  static String encode(List<FavoriteFolder> list) => jsonEncode([
    for (final f in list) {'path': f.path, 'name': f.name},
  ]);

  static List<FavoriteFolder> decode(String? json) {
    if (json == null || json.isEmpty) return const [];
    final Object? raw;
    try {
      raw = jsonDecode(json);
    } on FormatException {
      return const [];
    }
    if (raw is! List) return const [];
    var out = <FavoriteFolder>[];
    for (final item in raw) {
      if (item is! Map) continue;
      final path = item['path'];
      final name = item['name'];
      if (path is! String || path.isEmpty) continue;
      out = add(
        out,
        FavoriteFolder(path: path, name: name is String ? name : path),
      );
    }
    return out;
  }
}
