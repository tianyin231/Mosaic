import 'dart:ui';

import 'package:flutter/foundation.dart';

import 'package:mosaic/design/tokens/accent_presets.dart';
import 'package:mosaic/design/tokens/color_math.dart';

/// 颜色 tokens（DESIGN.md 第 2 节）。
///
/// 用 [AppColors.resolve] 按「浅色/深色 + 强调色 + 透明度」算出一整套颜色。
/// 界面代码通过 `context.tokens.colors` 取色，不要直接写颜色值。
@immutable
class AppColors {
  const AppColors({
    required this.bgBase,
    required this.bgSurface,
    required this.bgElevated,
    required this.content,
    required this.card,
    required this.cardStroke,
    required this.windowStroke,
    required this.scrim,
    required this.separator,
    required this.highlight,
    required this.fill,
    required this.fillStrong,
    required this.thumb,
    required this.knob,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.accent,
    required this.accentFill,
    required this.accentFillHover,
    required this.accentFillPressed,
    required this.onAccent,
    required this.accentInk,
    required this.accentSoft,
    required this.success,
    required this.warning,
    required this.danger,
    required this.dangerInk,
    required this.tags,
  });

  /// 透明度的范围（DESIGN.md 7.2）：再高文字就容易看不清
  static const double minTransparency = 0;
  static const double maxTransparency = 0.9;

  /// 按设置算出一整套颜色。
  ///
  /// - [accent]：用户选的强调色（深色模式下会自动和白色混合 12% 提亮）
  /// - [transparency]：**实际生效的**透明度，0–0.9。窗口不透明又没有背景图时应传 0（DESIGN.md 7.2）
  factory AppColors.resolve({
    required Brightness brightness,
    required Color accent,
    double transparency = 0,
  }) {
    final dark = brightness == Brightness.dark;
    final t = transparency.clamp(minTransparency, maxTransparency);
    // UI-3：底色比卡片暗一档，卡片和侧栏都能从底色里分出来
    final bgBase = dark ? const Color(0xFF111113) : const Color(0xFFEDEDF0);
    final bgSurface = dark ? const Color(0xFF1E1E21) : const Color(0xFFFFFFFF);
    final textPrimary = dark
        ? const Color(0xFFF2F2F4)
        : const Color(0xFF1C1C1E);
    final danger = dark ? const Color(0xFFFF6369) : const Color(0xFFE5484D);

    final accentColors = _AccentColors.resolve(
      accent: accent,
      dark: dark,
      surface: bgSurface,
      darkText: const Color(0xFF1C1C1E),
    );

    return AppColors(
      bgBase: bgBase,
      bgSurface: bgSurface,
      bgElevated: dark ? const Color(0xFF28282C) : const Color(0xFFFFFFFF),
      content: bgBase.withValues(alpha: 1 - t),
      card: bgSurface.withValues(alpha: 1 - t * 0.25),
      cardStroke: dark ? const Color(0x14FFFFFF) : const Color(0x0A000000),
      windowStroke: dark ? const Color(0x1AFFFFFF) : const Color(0x1A000000),
      scrim: dark ? const Color(0x73000000) : const Color(0x2E000000),
      separator: dark ? const Color(0x17FFFFFF) : const Color(0x14000000),
      highlight: dark ? const Color(0x12FFFFFF) : const Color(0x99FFFFFF),
      fill: dark ? const Color(0x12FFFFFF) : const Color(0x0D000000),
      fillStrong: dark ? const Color(0x21FFFFFF) : const Color(0x17000000),
      thumb: dark ? const Color(0xFF3A3A3F) : const Color(0xFFFFFFFF),
      knob: const Color(0xFFFFFFFF),
      textPrimary: textPrimary,
      textSecondary: dark ? const Color(0xFFA0A0A8) : const Color(0xFF6B6B72),
      textTertiary: dark ? const Color(0xFF6A6A72) : const Color(0xFFA5A5AD),
      accent: accentColors.base,
      accentFill: accentColors.fill,
      // 悬停：往文字色的方向混 10%；按下：叠一层黑 12%，稍微变暗（DESIGN.md 第 8 节）
      accentFillHover: Color.alphaBlend(
        accentColors.on.withValues(alpha: 0.10),
        accentColors.fill,
      ),
      accentFillPressed: Color.alphaBlend(
        const Color(0x1F000000),
        accentColors.fill,
      ),
      onAccent: accentColors.on,
      accentInk: accentColors.ink,
      accentSoft: accentColors.base.withValues(alpha: dark ? 0.22 : 0.12),
      success: dark ? const Color(0xFF3DD06C) : const Color(0xFF2DB55D),
      warning: dark ? const Color(0xFFFFB340) : const Color(0xFFE8930C),
      danger: danger,
      dangerInk: ColorMath.towards(
        danger,
        bgSurface,
        4.5,
        dark ? ColorMath.white : ColorMath.black,
      ),
      tags: [
        for (final hue in tagHues)
          TagColor._resolve(hue, dark: dark, surface: bgSurface),
      ],
    );
  }

  /// 名字色用的几种颜色（UI-7）：强调色预设里去掉黄（当字太暗、发脏）和石墨（像禁用）
  static final List<Color> tagHues = [
    for (final p in [
      AccentPreset.blue,
      AccentPreset.indigo,
      AccentPreset.purple,
      AccentPreset.pink,
      AccentPreset.red,
      AccentPreset.orange,
      AccentPreset.green,
      AccentPreset.teal,
    ])
      p.color,
  ];

  /// 名字色里的第几种：同一个名字永远是同一种（大小写、前后的空格不算），换了设备、重装也一样。
  /// 用 FNV-1a 自己算，不用 `String.hashCode`（Dart 不保证它每次运行都一样）
  static int tagIndexOf(String name, int count) {
    var h = 0x811c9dc5;
    for (final unit in name.trim().toLowerCase().codeUnits) {
      h = ((h ^ unit) * 0x01000193) & 0xffffffff;
    }
    return h % count;
  }

  /// 窗口和页面的最底层（不透明）
  final Color bgBase;

  /// 卡片、列表区域（不透明）
  final Color bgSurface;

  /// 弹窗、菜单
  final Color bgElevated;

  /// 内容区底色 = bgBase × (1 − 透明度)（DESIGN.md 7.1 第 3 层）
  final Color content;

  /// 卡片 = surface × (1 − 透明度 × 0.25)
  final Color card;

  /// 卡片的 1px 描边：浅色黑 4%（阴影已经分出层次），深色白 8%（深色没有阴影，全靠描边）
  final Color cardStroke;

  /// 桌面窗口的 1px 描边
  final Color windowStroke;

  /// 弹窗后面的遮罩
  final Color scrim;

  /// 分割线、浮层描边
  final Color separator;

  /// 浮层顶部 1px 高光
  final Color highlight;

  /// 按钮和输入框的底色、悬停
  final Color fill;

  /// 按下、侧栏选中项、进度条底
  final Color fillStrong;

  /// 分段控件里的选中块
  final Color thumb;

  /// 开关的圆形滑块（浅色深色都是白色）
  final Color knob;

  final Color textPrimary;
  final Color textSecondary;

  /// 提示、禁用
  final Color textTertiary;

  /// 强调色本身（深色模式下已提亮）。用于选中指示、进度条、开关等「色块」
  final Color accent;

  /// 强调色按钮的底色：白字对比度不够时，会比 [accent] 稍深一点
  final Color accentFill;

  /// 强调色按钮悬停、按下时的底色
  final Color accentFillHover;
  final Color accentFillPressed;

  /// 强调色按钮上的文字和图标颜色
  final Color onAccent;

  /// 强调色当文字或图标用时的颜色，和卡片底色对比度 ≥ 4.5
  final Color accentInk;

  /// 选中的列表项、图标底色
  final Color accentSoft;

  final Color success;
  final Color warning;

  /// 危险色本身（色块、图标底色）
  final Color danger;

  /// 危险色当文字或图标用时的颜色，和卡片底色对比度 ≥ 4.5（和 accentInk 同样的算法）
  final Color dangerInk;

  /// 名字色（[tagHues] 每种一个）：按名字给头像之类配不同的颜色，一眼分得开。用 [tagFor] 取
  final List<TagColor> tags;

  /// 这个名字的名字色（[tagIndexOf]）
  TagColor tagFor(String name) => tags[tagIndexOf(name, tags.length)];

  /// 浅色和深色之间的过渡（切换主题时的动画会用到）。
  static AppColors lerp(AppColors a, AppColors b, double t) {
    Color c(Color x, Color y) => Color.lerp(x, y, t)!;
    return AppColors(
      bgBase: c(a.bgBase, b.bgBase),
      bgSurface: c(a.bgSurface, b.bgSurface),
      bgElevated: c(a.bgElevated, b.bgElevated),
      content: c(a.content, b.content),
      card: c(a.card, b.card),
      cardStroke: c(a.cardStroke, b.cardStroke),
      windowStroke: c(a.windowStroke, b.windowStroke),
      scrim: c(a.scrim, b.scrim),
      separator: c(a.separator, b.separator),
      highlight: c(a.highlight, b.highlight),
      fill: c(a.fill, b.fill),
      fillStrong: c(a.fillStrong, b.fillStrong),
      thumb: c(a.thumb, b.thumb),
      knob: c(a.knob, b.knob),
      textPrimary: c(a.textPrimary, b.textPrimary),
      textSecondary: c(a.textSecondary, b.textSecondary),
      textTertiary: c(a.textTertiary, b.textTertiary),
      accent: c(a.accent, b.accent),
      accentFill: c(a.accentFill, b.accentFill),
      accentFillHover: c(a.accentFillHover, b.accentFillHover),
      accentFillPressed: c(a.accentFillPressed, b.accentFillPressed),
      onAccent: c(a.onAccent, b.onAccent),
      accentInk: c(a.accentInk, b.accentInk),
      accentSoft: c(a.accentSoft, b.accentSoft),
      success: c(a.success, b.success),
      warning: c(a.warning, b.warning),
      danger: c(a.danger, b.danger),
      dangerInk: c(a.dangerInk, b.dangerInk),
      tags: [
        for (var i = 0; i < a.tags.length; i++)
          TagColor.lerp(a.tags[i], b.tags[i], t),
      ],
    );
  }
}

/// 一种名字色：浅浅的底色 + 字的颜色（DESIGN 第 2 节「名字色」）
@immutable
class TagColor {
  const TagColor({required this.soft, required this.ink});

  /// 和 accentSoft 一样的算法：浅色模式下这种颜色 12%，深色 22%（先提亮 12%）
  factory TagColor._resolve(
    Color hue, {
    required bool dark,
    required Color surface,
  }) {
    final base = dark ? ColorMath.mix(hue, ColorMath.white, 0.12) : hue;
    final soft = base.withValues(alpha: dark ? 0.22 : 0.12);
    // 字放在底色上：和「底色叠在卡片上」的颜色对比度 ≥ 4.5（和 accentInk 一样往黑 / 往白调）
    final ink = ColorMath.towards(
      base,
      Color.alphaBlend(soft, surface),
      4.5,
      dark ? ColorMath.white : ColorMath.black,
    );
    return TagColor(soft: soft, ink: ink);
  }

  /// 底色（半透明）
  final Color soft;

  /// 放在 [soft] 上的字、图标
  final Color ink;

  static TagColor lerp(TagColor a, TagColor b, double t) => TagColor(
    soft: Color.lerp(a.soft, b.soft, t)!,
    ink: Color.lerp(a.ink, b.ink, t)!,
  );

  @override
  bool operator ==(Object other) =>
      other is TagColor && other.soft == soft && other.ink == ink;

  @override
  int get hashCode => Object.hash(soft, ink);
}

/// 强调色的派生颜色（DESIGN.md 第 2 节「强调色按钮的文字颜色」）。
class _AccentColors {
  const _AccentColors(this.base, this.fill, this.on, this.ink);

  factory _AccentColors.resolve({
    required Color accent,
    required bool dark,
    required Color surface,
    required Color darkText,
  }) {
    const white = ColorMath.white;
    final opaque = accent.withValues(alpha: 1);
    final base = dark ? ColorMath.mix(opaque, white, 0.12) : opaque;

    var fill = base;
    var on = white;
    if (ColorMath.contrast(white, base) >= 4.5) {
      on = white;
    } else if (ColorMath.luminance(base) >= 0.3 &&
        ColorMath.contrast(darkText, base) >= 4.5) {
      on = darkText;
    } else {
      fill = ColorMath.towards(base, white, 4.5, ColorMath.black);
    }

    final ink = ColorMath.towards(
      base,
      surface,
      4.5,
      dark ? white : ColorMath.black,
    );
    return _AccentColors(base, fill, on, ink);
  }

  final Color base;
  final Color fill;
  final Color on;
  final Color ink;
}
