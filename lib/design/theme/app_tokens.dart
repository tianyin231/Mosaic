import 'package:material_ui/material_ui.dart';

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/tokens/colors.dart';
import 'package:mosaic/design/tokens/glass.dart';
import 'package:mosaic/design/tokens/radii.dart';
import 'package:mosaic/design/tokens/shadows.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/design/tokens/typography.dart';

/// 窗口最底下一层是什么（DESIGN.md 7.1 的第 1、2 层）。
enum WindowBackdrop {
  /// 什么都透不出来：外壳画实色底，透明度不起作用
  solid,

  /// 系统的窗口材质（云母、亚克力、透明），直接透出桌面
  desktop,

  /// App 自己画的背景图（P1-7）
  image,
}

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
    this.backdrop = WindowBackdrop.solid,
  });

  /// 设备形态：决定字号、页面边距、最小点击区域
  final FormFactor formFactor;
  final AppColors colors;
  final AppTypography text;
  final AppRadii radii;
  final AppShadows shadows;
  final AppGlass glass;
  final DensityMetrics density;

  /// 窗口最底下是什么：纯色、系统材质（透出桌面）还是背景图（DESIGN.md 7.1）
  final WindowBackdrop backdrop;

  /// 窗口能不能透出后面的东西。为 false 时透明度不起作用，外壳要画实色底
  bool get seeThrough => backdrop != WindowBackdrop.solid;

  /// 侧栏要不要做 App 内部的实时模糊：只有后面是 App 自己画的背景图时才要。
  ///
  /// 纯色模糊了看不出来；系统材质已经由系统模糊过桌面，Flutter 的 BackdropFilter
  /// 又看不到桌面，再模糊一层只会让侧栏变得不透明，还白白耗性能（DESIGN.md 7.4）
  bool get sidebarBlurs => backdrop == WindowBackdrop.image;

  @override
  AppTokens copyWith({
    FormFactor? formFactor,
    AppColors? colors,
    AppTypography? text,
    AppRadii? radii,
    AppShadows? shadows,
    AppGlass? glass,
    DensityMetrics? density,
    WindowBackdrop? backdrop,
  }) {
    return AppTokens(
      formFactor: formFactor ?? this.formFactor,
      colors: colors ?? this.colors,
      text: text ?? this.text,
      radii: radii ?? this.radii,
      shadows: shadows ?? this.shadows,
      glass: glass ?? this.glass,
      density: density ?? this.density,
      backdrop: backdrop ?? this.backdrop,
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
      backdrop: t < 0.5 ? backdrop : other.backdrop,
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
