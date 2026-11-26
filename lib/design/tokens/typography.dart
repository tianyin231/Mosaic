import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'package:mosaic/core/platform/form_factor.dart';

/// 字体 tokens（DESIGN.md 第 3 节）。
///
/// 样式里**不带颜色**：文字颜色默认继承 DefaultTextStyle（主题里是 textPrimary），
/// 需要别的颜色时用 `copyWith(color: ...)`，颜色从 `context.tokens.colors` 取。
@immutable
class AppTypography {
  const AppTypography({
    required this.largeTitle,
    required this.title,
    required this.headline,
    required this.body,
    required this.callout,
    required this.caption,
  });

  /// 按设备形态取一套字号：电脑和手机的字号不同（手机离眼睛近、用手指点，字更大）。
  factory AppTypography.of(FormFactor formFactor) {
    final mobile = formFactor == FormFactor.mobile;
    return AppTypography(
      largeTitle: _style(mobile ? 30 : 26, mobile ? 36 : 32, FontWeight.w700),
      title: _style(mobile ? 22 : 20, mobile ? 28 : 26, FontWeight.w600),
      headline: _style(mobile ? 17 : 15, mobile ? 22 : 20, FontWeight.w600),
      body: _style(mobile ? 16 : 14, mobile ? 22 : 20, FontWeight.w400),
      callout: _style(mobile ? 15 : 13, mobile ? 20 : 18, FontWeight.w400),
      caption: _style(mobile ? 12 : 11, mobile ? 16 : 14, FontWeight.w500),
    );
  }

  /// 字母和数字用打包进 App 的 Inter（见 pubspec.yaml 的 fonts）
  static const String fontFamily = 'Inter';

  /// 中文用系统字体兜底：Windows → 微软雅黑 UI，苹果 → 苹方，安卓和 Linux → 思源黑体（Noto）。
  ///
  /// 系统里没有的字体会被跳过。Windows 上一定要写明微软雅黑，
  /// 否则 Flutter 可能挑一个日文字体来显示汉字，字形会不对。
  static const List<String> fontFamilyFallback = <String>[
    'Microsoft YaHei UI',
    'Microsoft YaHei',
    'PingFang SC',
    'Noto Sans CJK SC',
    'Noto Sans SC',
  ];

  /// 代码、纯文本预览用的等宽字体：Windows → Cascadia Mono / Consolas，苹果 → SF Mono / Menlo，
  /// 安卓 → Roboto Mono / Droid Sans Mono；中文仍然用上面的中文字体兜底
  static const String monoFamily = 'Cascadia Mono';
  static const List<String> monoFallback = <String>[
    'Consolas',
    'SF Mono',
    'Menlo',
    'Roboto Mono',
    'Droid Sans Mono',
    'monospace',
    ...fontFamilyFallback,
  ];

  /// 代码预览的行高（字号的倍数）
  static const double codeLineHeight = 1.55;

  /// 把 [base] 换成等宽字体
  static TextStyle mono(TextStyle base) => base.copyWith(
    fontFamily: monoFamily,
    fontFamilyFallback: monoFallback,
    letterSpacing: 0,
  );

  /// 等宽数字：时间、进度、验证码用，数字跳动时不会左右晃。
  /// 用法：`style.copyWith(fontFeatures: AppTypography.tabularFigures)`
  static const List<FontFeature> tabularFigures = <FontFeature>[
    FontFeature.tabularFigures(),
  ];

  /// 页面大标题，700
  final TextStyle largeTitle;

  /// 区块标题，600
  final TextStyle title;

  /// 列表标题、强调，600
  final TextStyle headline;

  /// 正文，400
  final TextStyle body;

  /// 次要信息，400
  final TextStyle callout;

  /// 标签、时间，500
  final TextStyle caption;

  static TextStyle _style(double size, double lineHeight, FontWeight weight) {
    return TextStyle(
      fontFamily: fontFamily,
      fontFamilyFallback: fontFamilyFallback,
      fontSize: size,
      height: lineHeight / size,
      // 行距上下平均分配（和网页一样），文字在行内垂直居中
      leadingDistribution: TextLeadingDistribution.even,
      fontWeight: weight,
      letterSpacing: _tracking(size),
    );
  }

  /// 20 号及以上的大字稍微收紧字距（DESIGN.md 第 3 节：-0.2 到 -0.4）。
  static double _tracking(double size) {
    if (size >= 26) return -0.4;
    if (size >= 20) return -0.2;
    return 0;
  }

  static AppTypography lerp(AppTypography a, AppTypography b, double t) {
    TextStyle s(TextStyle x, TextStyle y) => TextStyle.lerp(x, y, t)!;
    return AppTypography(
      largeTitle: s(a.largeTitle, b.largeTitle),
      title: s(a.title, b.title),
      headline: s(a.headline, b.headline),
      body: s(a.body, b.body),
      callout: s(a.callout, b.callout),
      caption: s(a.caption, b.caption),
    );
  }
}
