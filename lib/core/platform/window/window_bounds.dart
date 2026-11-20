import 'dart:ui';

import 'package:flutter/foundation.dart';

/// 保存的窗口位置和大小（逻辑像素），以及是否最大化。
@immutable
class WindowBounds {
  const WindowBounds(this.rect, {this.maximized = false});

  final Rect rect;
  final bool maximized;

  /// 存进设置用的格式：`[左, 上, 宽, 高, 是否最大化]`
  List<String> encode() => [
    rect.left.toStringAsFixed(0),
    rect.top.toStringAsFixed(0),
    rect.width.toStringAsFixed(0),
    rect.height.toStringAsFixed(0),
    maximized ? '1' : '0',
  ];

  /// 读取保存的格式；格式不对时返回 null（当作没保存过）
  static WindowBounds? decode(List<String>? values) {
    if (values == null || values.length != 5) return null;
    final n = values.take(4).map(double.tryParse).toList();
    if (n.any((v) => v == null)) return null;
    final rect = Rect.fromLTWH(n[0]!, n[1]!, n[2]!, n[3]!);
    if (rect.width <= 0 || rect.height <= 0) return null;
    return WindowBounds(rect, maximized: values[4] == '1');
  }

  /// 保存的位置还能用吗：窗口顶部（标题栏那一条）要有足够大的一块落在某个屏幕的可用区域里，
  /// 否则用户拖不到它（比如上次在外接显示器上，这次没接）。
  ///
  /// - [screens]：每个屏幕的可用区域（去掉任务栏）
  /// - 能用就返回原位置（大小超过屏幕时缩小到屏幕内），不能用返回 null
  static Rect? fitToScreens(Rect saved, List<Rect> screens) {
    const grabHeight = 40.0;
    const minVisible = 80.0;
    final titleStrip = Rect.fromLTWH(
      saved.left,
      saved.top,
      saved.width,
      grabHeight,
    );
    for (final screen in screens) {
      final overlap = titleStrip.intersect(screen);
      if (overlap.width >= minVisible && overlap.height > 0) {
        return Rect.fromLTWH(
          saved.left,
          saved.top,
          saved.width.clamp(1, screen.width),
          saved.height.clamp(1, screen.height),
        );
      }
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is WindowBounds &&
      other.rect == rect &&
      other.maximized == maximized;

  @override
  int get hashCode => Object.hash(rect, maximized);
}
