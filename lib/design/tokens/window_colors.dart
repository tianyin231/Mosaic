import 'dart:ui';

/// 窗口按钮的固定颜色（DESIGN.md 第 11 节），不随浅色/深色和强调色变化。
abstract final class WindowButtonColors {
  /// 「mac 圆点」：关闭、最小化、最大化（原型）
  static const Color close = Color(0xFFFF5F57);
  static const Color minimize = Color(0xFFFEBC2E);
  static const Color zoom = Color(0xFF28C840);

  /// 圆点的 0.5px 描边：黑 15%
  static const Color dotStroke = Color(0x26000000);

  /// 鼠标移到圆点上时显示的符号：黑 55%
  static const Color dotGlyph = Color(0x8C000000);

  /// 「Windows 原生」关闭按钮：悬停时红底白字（和 Windows 11 一样）
  static const Color closeHover = Color(0xFFC42B1C);
  static const Color closePressed = Color(0xFFC83C31);
  static const Color closeGlyph = Color(0xFFFFFFFF);
}
