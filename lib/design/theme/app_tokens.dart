import 'package:material_ui/material_ui.dart';

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/tokens/colors.dart';
import 'package:mosaic/design/tokens/glass.dart';
import 'package:mosaic/design/tokens/radii.dart';
import 'package:mosaic/design/tokens/shadows.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/design/tokens/typography.dart';

/// 挂在主题上的整套设计 tokens。界面代码通过 `context.tokens` 取用：
///
/// ```dart
/// final t = context.tokens;
/// Container(
///   padding: EdgeInsets.all(t.density.cardPadding),
///   decoration: BoxDecoration(
///     color: t.colors.card,
///     borderRadius: BorderRadius.circular(t.radii.lg),
///   ),
///   child: Text('标题', style: t.text.headline),
/// );
/// ```
///
/// 不随设置变化的 tokens 直接用静态常量：`AppSpacing`、`AppMotion`、`AppLayout`、`AppIconSizes`。
@immutable
class AppTokens extends ThemeExtension<AppTokens> {
  const AppTokens({
    required this.formFactor,
    required this.colors,
    required this.text,
    required this.radii,
    required this.shadows,
    required this.glass,
    required this.density,
    this.seeThrough = false,
  });

  /// 设备形态：决定字号、页面边距、最小点击区域
  final FormFactor formFactor;
  final AppColors colors;
  final AppTypography text;
  final AppRadii radii;
  final AppShadows shadows;
  final AppGlass glass;
  final DensityMetrics density;

  /// 窗口能不能透出后面的东西（窗口材质不是「不透明」，或者设了背景图）。
  /// 为 false 时侧栏不需要实时模糊（后面只有纯色，模糊了也看不出来，白白耗性能）
  final bool seeThrough;

  @override
  AppTokens copyWith({
    FormFactor? formFactor,
    AppColors? colors,
    AppTypography? text,
    AppRadii? radii,
    AppShadows? shadows,
    AppGlass? glass,
    DensityMetrics? density,
    bool? seeThrough,
  }) {
    return AppTokens(
      formFactor: formFactor ?? this.formFactor,
      colors: colors ?? this.colors,
      text: text ?? this.text,
      radii: radii ?? this.radii,
      shadows: shadows ?? this.shadows,
      glass: glass ?? this.glass,
      density: density ?? this.density,
      seeThrough: seeThrough ?? this.seeThrough,
    );
  }

  /// 切换浅色/深色、改设置时，主题会用这个方法做平滑过渡。
  /// 能渐变的（颜色、阴影、圆角、毛玻璃）渐变；不能渐变的（设备形态、密度）在中点切换。
  @override
  AppTokens lerp(covariant AppTokens? other, double t) {
    if (other == null || identical(this, other)) return this;
    return AppTokens(
      formFactor: t < 0.5 ? formFactor : other.formFactor,
      colors: AppColors.lerp(colors, other.colors, t),
      text: AppTypography.lerp(text, other.text, t),
      radii: AppRadii.lerp(radii, other.radii, t),
      shadows: AppShadows.lerp(shadows, other.shadows, t),
      glass: AppGlass.lerp(glass, other.glass, t),
      density: t < 0.5 ? density : other.density,
      seeThrough: t < 0.5 ? seeThrough : other.seeThrough,
    );
  }
}

extension AppTokensContext on BuildContext {
  /// 当前主题的设计 tokens。
  AppTokens get tokens {
    final tokens = Theme.of(this).extension<AppTokens>();
    assert(tokens != null, '主题里没有 AppTokens：请用 AppTheme.build() 生成主题');
    return tokens!;
  }
}
