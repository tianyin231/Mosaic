import 'dart:math' as math;
import 'dart:ui';

/// 颜色计算：对比度、混合、自动调色。
///
/// 算法和 P1-1 原型完全一致：在 8 位整数 RGB 上计算，每次混合后四舍五入。
/// 这样 App 算出来的颜色和用户在原型里确认过的颜色一模一样。
abstract final class ColorMath {
  static const Color white = Color(0xFFFFFFFF);
  static const Color black = Color(0xFF000000);

  /// WCAG 2.0 的相对亮度（0 = 纯黑，1 = 纯白）。只看 RGB，忽略透明度。
  static double luminance(Color color) {
    double linear(int channel) {
      final v = channel / 255;
      return v <= 0.03928
          ? v / 12.92
          : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
    }

    return 0.2126 * linear(_r(color)) +
        0.7152 * linear(_g(color)) +
        0.0722 * linear(_b(color));
  }

  /// 两个颜色的对比度，范围 1–21。正文文字要求 ≥ 4.5。
  static double contrast(Color a, Color b) {
    final x = luminance(a);
    final y = luminance(b);
    return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
  }

  /// 把 [a] 往 [b] 混合比例 [t]（0 = 全是 a，1 = 全是 b），结果不透明。
  static Color mix(Color a, Color b, double t) {
    int channel(int from, int to) =>
        (from + (to - from) * t).round().clamp(0, 255);

    return Color.fromARGB(
      255,
      channel(_r(a), _r(b)),
      channel(_g(a), _g(b)),
      channel(_b(a), _b(b)),
    );
  }

  /// 把 [color] 每次往 [direction] 混合 8%，直到它和 [against] 的对比度达到 [target]。
  ///
  /// 最多推 24 次；本来就够的话原样返回。
  static Color towards(
    Color color,
    Color against,
    double target,
    Color direction,
  ) {
    var result = color;
    for (var i = 0; i < 24 && contrast(result, against) < target; i++) {
      result = mix(result, direction, 0.08);
    }
    return result;
  }

  static int _r(Color c) => (c.r * 255).round();
  static int _g(Color c) => (c.g * 255).round();
  static int _b(Color c) => (c.b * 255).round();
}
