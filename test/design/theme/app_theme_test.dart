import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/dev/gallery_page.dart';
import 'package:mosaic/app/app.dart';
import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/theme/app_theme.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/theme/appearance.dart';
import 'package:mosaic/design/tokens/accent_presets.dart';
import 'package:mosaic/design/tokens/spacing.dart';

import '../../helpers/app_harness.dart';

ThemeData build(
  Brightness brightness, {
  AppearanceSettings settings = const AppearanceSettings(),
  FormFactor formFactor = FormFactor.desktop,
  WindowBackdrop backdrop = WindowBackdrop.solid,
}) => AppTheme.build(
  brightness: brightness,
  settings: settings,
  formFactor: formFactor,
  backdrop: backdrop,
);

void main() {
  test('浅色和深色主题都带着 AppTokens，Material 的颜色也对得上', () {
    for (final brightness in Brightness.values) {
      final theme = build(brightness);
      final tokens = theme.extension<AppTokens>()!;
      expect(theme.brightness, brightness);
      expect(theme.colorScheme.primary, tokens.colors.accentFill);
      expect(theme.colorScheme.onPrimary, tokens.colors.onAccent);
      expect(theme.scaffoldBackgroundColor, tokens.colors.content);
      expect(theme.textTheme.bodyMedium!.color, tokens.colors.textPrimary);
      expect(theme.textTheme.bodyMedium!.fontFamily, 'Inter');
      expect(theme.splashFactory, NoSplash.splashFactory);
    }
  });

  test('外观设置会传到 tokens 里', () {
    final theme = build(
      Brightness.light,
      settings: AppearanceSettings(
        accent: AccentPreset.green.color,
        cornerScale: 1.5,
        density: UiDensity.compact,
        glassStrength: 0,
      ),
    );
    final t = theme.extension<AppTokens>()!;
    expect(t.colors.accent, AccentPreset.green.color);
    expect(t.radii.lg, 21);
    expect(t.density.desktopListRow, 34);
    expect(t.glass.blurs, isFalse);
  });

  test('窗口不能透出后面时，透明度设置不起作用', () {
    const settings = AppearanceSettings(transparency: 0.5);
    final opaque = build(Brightness.light, settings: settings);
    final seeThrough = build(
      Brightness.light,
      settings: settings,
      backdrop: WindowBackdrop.desktop,
    );
    expect(opaque.extension<AppTokens>()!.colors.content.a, 1);
    expect(
      seeThrough.extension<AppTokens>()!.colors.content.a,
      closeTo(0.5, 1e-6),
    );
  });

  test('字号按设备形态区分', () {
    final desktop = build(Brightness.light).extension<AppTokens>()!;
    final mobile = build(
      Brightness.light,
      formFactor: FormFactor.mobile,
    ).extension<AppTokens>()!;
    expect(desktop.text.body.fontSize, 14);
    expect(mobile.text.body.fontSize, 16);
    expect(desktop.text.largeTitle.height! * 26, closeTo(32, 1e-9));
  });

  test('主题切换的过渡能正常插值', () {
    final light = build(Brightness.light).extension<AppTokens>()!;
    final dark = build(Brightness.dark).extension<AppTokens>()!;
    final mid = light.lerp(dark, 0.5);
    expect(mid.colors.bgBase, isNot(light.colors.bgBase));
    expect(mid.colors.bgBase, isNot(dark.colors.bgBase));
    expect(light.lerp(dark, 1).colors.bgBase, dark.colors.bgBase);
    expect(light.lerp(null, 0.5), same(light));
  });

  testWidgets('App 里能用 context.tokens 取到 tokens，改设置后主题跟着变', (tester) async {
    final container = testContainer();
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const MosaicApp()),
    );
    await tester.pumpAndSettle();

    AppTokens tokens() => tester.element(find.byType(GalleryPage)).tokens;
    expect(tokens().colors.accent, AppearanceSettings.defaultAccent);

    await container
        .read(appearanceProvider.notifier)
        .update(
          (s) => s.copyWith(
            themeMode: ThemeMode.dark,
            accent: AccentPreset.pink.color,
          ),
        );
    await tester.pumpAndSettle();
    final t = tokens();
    expect(t.colors.bgBase, const Color(0xFF141416));
    // 深色模式下强调色会提亮，所以不等于原色
    expect(t.colors.accent, isNot(AccentPreset.pink.color));
  });

  test('桌面系统是电脑档，手机系统是手机档', () {
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    expect(currentFormFactor, FormFactor.desktop);
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(currentFormFactor, FormFactor.mobile);
  });
}
