import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';

/// 圆角 tokens（DESIGN.md 第 5 节）。
///
/// 所有圆角都乘以用户设置的「圆角大小」比例（50%–160%），结果保留一位小数，和原型一致。
@immutable
class AppRadii {
  const AppRadii({
    required this.scale,
    required this.xs,
    required this.sm,
    required this.md,
    required this.lg,
    required this.xl,
    required this.window,
    required this.segmentThumb,
  });

  /// [scale]：圆角大小比例，会被限制在 [minScale]–[maxScale] 之间。
  factory AppRadii.scaled(double scale) {
    final k = scale.clamp(minScale, maxScale);
    double r(double base) => _round1(base * k);
    return AppRadii(
      scale: k,
      xs: r(4),
      sm: r(7),
      md: r(10),
      lg: r(14),
      xl: r(20),
      window: r(12),
      segmentThumb: math.max(2, _round1(7 * k - 2)),
    );
  }

  static const double minScale = 0.5;
  static const double maxScale = 1.6;

  /// 实际生效的比例
  final double scale;

  /// 小标签、进度条
  final double xs;

  /// 按钮、输入框
  final double sm;

  /// 列表项的选中背景、小卡片
  final double md;

  /// 卡片、首页小组件
  final double lg;

  /// 弹窗、Sheet、Dock
  final double xl;

  /// 桌面窗口
  final double window;

  /// 分段控件里的选中块 = 7 × 比例 − 2（最小 2）
  final double segmentThumb;

  /// 嵌套圆角：内层圆角 = 外层圆角 − 两者之间的内边距（最小为 0）。
  static double nested(double outer, double padding) =>
      math.max(0, outer - padding);

  static AppRadii lerp(AppRadii a, AppRadii b, double t) {
    double l(double x, double y) => lerpDouble(x, y, t)!;
    return AppRadii(
      scale: l(a.scale, b.scale),
      xs: l(a.xs, b.xs),
      sm: l(a.sm, b.sm),
      md: l(a.md, b.md),
      lg: l(a.lg, b.lg),
      xl: l(a.xl, b.xl),
      window: l(a.window, b.window),
      segmentThumb: l(a.segmentThumb, b.segmentThumb),
    );
  }

  static double _round1(double v) => (v * 10).round() / 10;
}
