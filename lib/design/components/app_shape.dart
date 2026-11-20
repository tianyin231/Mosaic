import 'package:flutter/widgets.dart';

/// 统一的圆角形状。所有组件都通过这里画圆角，方便一处切换。
abstract final class AppShape {
  /// true：连续曲率圆角（拐角过渡更顺滑，和 macOS/iOS 的圆角一样）。
  ///
  /// DESIGN.md 第 5 节：前提是四个平台显示都正常。如果某个平台有问题，改成 false
  /// 就全局退回普通圆角。
  static const bool continuous = true;

  /// 形状的边框描述，给 ShapeDecoration、Material 这类需要 ShapeBorder 的地方用。
  static OutlinedBorder border(
    double radius, {
    BorderSide side = BorderSide.none,
  }) {
    final r = BorderRadius.circular(radius);
    return continuous
        ? RoundedSuperellipseBorder(borderRadius: r, side: side)
        : RoundedRectangleBorder(borderRadius: r, side: side);
  }

  /// 形状的轮廓路径，自己画东西时用。
  static Path path(Rect rect, double radius) =>
      border(radius).getOuterPath(rect);

  /// 按形状裁剪子组件。
  static Widget clip({required double radius, required Widget child}) {
    final r = BorderRadius.circular(radius);
    return continuous
        ? ClipRSuperellipse(borderRadius: r, child: child)
        : ClipRRect(borderRadius: r, child: child);
  }
}
