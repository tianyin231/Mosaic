import 'package:flutter/foundation.dart';

/// 路径的小工具（纯逻辑）。Windows 路径（`C:\a\b`）和 Unix 路径（`/storage/emulated/0/a`）都认，
/// 不看当前系统，只看路径本身，方便测试。
abstract final class FilePaths {
  /// Windows 风格：盘符开头，或者里面有反斜杠
  static bool isWindows(String path) =>
      RegExp(r'^[A-Za-z]:').hasMatch(path) || path.contains(r'\');

  static String separatorOf(String path) => isWindows(path) ? r'\' : '/';

  /// 去掉末尾多余的分隔符（根目录 `C:\`、`/` 保留）
  static String normalize(String path) {
    final sep = separatorOf(path);
    var p = path;
    while (p.length > 1 && p.endsWith(sep) && !_isRoot(p)) {
      p = p.substring(0, p.length - 1);
    }
    if (RegExp(r'^[A-Za-z]:$').hasMatch(p)) p = '$p\\';
    return p;
  }

  static bool _isRoot(String p) =>
      p == '/' || RegExp(r'^[A-Za-z]:\\$').hasMatch(p);

  static bool isRoot(String path) => _isRoot(normalize(path));

  /// 最后一段的名字；根目录返回它自己（`C:`、`/`）
  static String nameOf(String path) {
    final p = normalize(path);
    if (_isRoot(p)) return p.endsWith(r'\') ? p.substring(0, 2) : p;
    final sep = separatorOf(p);
    return p.substring(p.lastIndexOf(sep) + 1);
  }

  /// 上一级；已经是根目录时返回 null
  static String? parentOf(String path) {
    final p = normalize(path);
    if (_isRoot(p)) return null;
    final sep = separatorOf(p);
    final i = p.lastIndexOf(sep);
    if (i < 0) return null;
    if (i == 0) return '/';
    final parent = p.substring(0, i);
    return normalize(parent);
  }

  static String join(String dir, String name) {
    final d = normalize(dir);
    final sep = separatorOf(d);
    return d.endsWith(sep) ? '$d$name' : '$d$sep$name';
  }

  /// [path] 是不是 [dir] 本身或者在它下面
  static bool isWithin(String path, String dir) {
    final p = normalize(path);
    final d = normalize(dir);
    if (p == d) return true;
    final sep = separatorOf(d);
    return p.startsWith(d.endsWith(sep) ? d : '$d$sep');
  }

  /// 面包屑：从 [base]（比如手机的内部存储）或者根目录开始，每一段一个。
  /// 第一段在 [base] 时 `isBase` 为 true，界面换成「内部存储」这样的名字
  static List<PathCrumb> crumbsOf(String path, {String? base}) {
    final p = normalize(path);
    final crumbs = <PathCrumb>[];
    String? cur = p;
    while (cur != null) {
      final atBase = base != null && cur == normalize(base);
      crumbs.add(PathCrumb(name: nameOf(cur), path: cur, isBase: atBase));
      if (atBase) break;
      cur = parentOf(cur);
    }
    return crumbs.reversed.toList();
  }
}

@immutable
class PathCrumb {
  const PathCrumb({
    required this.name,
    required this.path,
    this.isBase = false,
  });

  final String name;
  final String path;
  final bool isBase;

  @override
  bool operator ==(Object other) =>
      other is PathCrumb &&
      other.name == name &&
      other.path == path &&
      other.isBase == isBase;

  @override
  int get hashCode => Object.hash(name, path, isBase);

  @override
  String toString() => 'PathCrumb($name, $path${isBase ? ', base' : ''})';
}
