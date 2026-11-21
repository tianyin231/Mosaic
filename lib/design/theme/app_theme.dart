import 'package:material_ui/material_ui.dart';

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/theme/page_transitions.dart';
import 'package:mosaic/design/theme/appearance.dart';
import 'package:mosaic/design/tokens/colors.dart';
import 'package:mosaic/design/tokens/glass.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/radii.dart';
import 'package:mosaic/design/tokens/shadows.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/design/tokens/typography.dart';

/// 根据外观设置生成浅色或深色主题。
///
/// 我们自己的组件只读 `context.tokens`；这里同时把颜色和字体填进 Material 的
/// ThemeData，这样 Material 自带的东西（默认文字样式、选中文字的颜色等）也和设计一致。
abstract final class AppTheme {
  /// - [backdrop]：窗口最底下是什么。是 [WindowBackdrop.solid] 时透明度不起作用，
  ///   内容区和卡片都是实色（DESIGN.md 7.2）
  static ThemeData build({
    required Brightness brightness,
    required AppearanceSettings settings,
    required FormFactor formFactor,
    WindowBackdrop backdrop = WindowBackdrop.solid,
  }) {
    final seeThrough = backdrop != WindowBackdrop.solid;
    final colors = AppColors.resolve(
      brightness: brightness,
      accent: settings.accent,
      transparency: seeThrough ? settings.transparency : 0,
    );
    final text = AppTypography.of(formFactor);
    final tokens = AppTokens(
      formFactor: formFactor,
      colors: colors,
      text: text,
      radii: AppRadii.scaled(settings.cornerScale),
      shadows: AppShadows.of(brightness),
      glass: AppGlass.resolve(
        brightness: brightness,
        strength: settings.glassStrength,
      ),
      density: DensityMetrics.of(settings.density),
      backdrop: backdrop,
    );

    return ThemeData(
      brightness: brightness,
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: colors.accentFill,
        onPrimary: colors.onAccent,
        secondary: colors.accentFill,
        onSecondary: colors.onAccent,
        error: colors.danger,
        onError: const Color(0xFFFFFFFF),
        surface: colors.bgSurface,
        onSurface: colors.textPrimary,
      ),
      scaffoldBackgroundColor: colors.content,
      canvasColor: colors.content,
      dividerColor: colors.separator,
      fontFamily: AppTypography.fontFamily,
      fontFamilyFallback: AppTypography.fontFamilyFallback,
      textTheme: _textTheme(text, colors),
      iconTheme: IconThemeData(
        color: colors.textPrimary,
        size: formFactor == FormFactor.mobile
            ? AppIconSizes.mobileNav
            : AppIconSizes.toolbar,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: colors.accent,
        selectionColor: colors.accent.withValues(alpha: 0.30),
        selectionHandleColor: colors.accent,
      ),
      // 不要 Material 的水波纹和按下高亮（DESIGN.md 第 12 节）
      splashFactory: NoSplash.splashFactory,
      splashColor: const Color(0x00000000),
      highlightColor: const Color(0x00000000),
      hoverColor: colors.fill,
      focusColor: colors.accentSoft,
      // 所有平台都用同一套页面切换动画（DESIGN.md 第 8 节）
      pageTransitionsTheme: PageTransitionsTheme(
        builders: {
          for (final platform in TargetPlatform.values)
            platform: const AppPageTransitionsBuilder(),
        },
      ),
      extensions: <ThemeExtension<dynamic>>[tokens],
    );
  }

  /// 把我们的字号对应到 Material 的 TextTheme 上。
  static TextTheme _textTheme(AppTypography t, AppColors colors) {
    return TextTheme(
      displayLarge: t.largeTitle,
      displayMedium: t.largeTitle,
      displaySmall: t.largeTitle,
      headlineLarge: t.largeTitle,
      headlineMedium: t.largeTitle,
      headlineSmall: t.title,
      titleLarge: t.title,
      titleMedium: t.headline,
      titleSmall: t.headline,
      bodyLarge: t.body,
      bodyMedium: t.body,
      bodySmall: t.callout,
      labelLarge: t.headline,
      labelMedium: t.callout,
      labelSmall: t.caption,
    ).apply(bodyColor: colors.textPrimary, displayColor: colors.textPrimary);
  }
}
