import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/app.dart';
import 'package:mosaic/app/shell/branch_switcher.dart';
import 'package:mosaic/design/theme/appearance.dart';
import 'package:mosaic/design/tokens/accent_presets.dart';
import 'package:mosaic/design/tokens/motion.dart';
import 'package:mosaic/design/tokens/spacing.dart';

import '../helpers/app_harness.dart';

void main() {
  Future<ProviderContainer> pumpApp(WidgetTester tester) async {
    final c = ProviderContainer(overrides: testAppOverrides());
    addTearDown(c.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: c, child: const MosaicApp()),
    );
    await tester.pumpAndSettle();
    return c;
  }

  void update(
    ProviderContainer c,
    AppearanceSettings Function(AppearanceSettings) change,
  ) => c.read(appearanceProvider.notifier).update(change);

  testWidgets('切换浅色/深色：旧画面盖在上面淡出，结束后移除', (tester) async {
    final c = await pumpApp(tester);
    update(c, (s) => s.copyWith(themeMode: ThemeMode.dark));
    await tester.pump();
    expect(find.byType(RawImage), findsOneWidget);
    // 主题本身是一次切换过去的，不是逐帧渐变
    expect(
      Theme.of(tester.element(find.byType(BranchSwitcher))).brightness,
      Brightness.dark,
    );

    await tester.pump(AppMotion.standard);
    await tester.pumpAndSettle();
    expect(find.byType(RawImage), findsNothing);
  });

  testWidgets('换强调色也有过渡', (tester) async {
    final c = await pumpApp(tester);
    update(c, (s) => s.copyWith(accent: AccentPreset.green.color));
    await tester.pump();
    expect(find.byType(RawImage), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('改密度、圆角、毛玻璃直接生效，没有过渡', (tester) async {
    final c = await pumpApp(tester);
    update(
      c,
      (s) => s.copyWith(
        density: UiDensity.compact,
        cornerScale: 1.4,
        glassStrength: 0,
      ),
    );
    await tester.pump();
    expect(find.byType(RawImage), findsNothing);
  });
}
