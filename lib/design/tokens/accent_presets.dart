import 'dart:ui';

/// 强调色预设（DESIGN.md 第 2 节）。用户也可以选任意颜色。
///
/// 枚举名会用来保存设置，定下来就不要改。
enum AccentPreset {
  blue(Color(0xFF0A7AFF)),
  indigo(Color(0xFF5856D6)),
  purple(Color(0xFFA259FF)),
  pink(Color(0xFFFF4F8B)),
  red(Color(0xFFFF453A)),
  orange(Color(0xFFFF8A00)),
  yellow(Color(0xFFFFC400)),
  green(Color(0xFF30C25A)),
  teal(Color(0xFF20B2C8)),
  graphite(Color(0xFF8E8E93));

  const AccentPreset(this.color);

  final Color color;
}
