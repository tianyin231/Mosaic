import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/theme/appearance.dart';

import '../../helpers/theme_harness.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('${brightness.name}：三种毛玻璃都能正常绘制', (tester) async {
      await pumpThemed(
        tester,
        const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            GlassPanel(
              kind: GlassKind.bar,
              child: SizedBox(width: 200, height: 40),
            ),
            GlassPanel(
              kind: GlassKind.sidebar,
              child: SizedBox(width: 200, height: 40),
            ),
            GlassPanel(
              kind: GlassKind.popover,
              child: SizedBox(width: 200, height: 40),
            ),
          ],
        ),
        brightness: brightness,
      );
      expect(tester.takeException(), isNull);
      // 窗口不透明时，侧栏后面只有纯色，不做实时模糊
      expect(find.byType(BackdropFilter), findsNWidgets(2));
    });
  }

  testWidgets('窗口能透出后面时，侧栏也做实时模糊', (tester) async {
    await pumpThemed(
      tester,
      const GlassPanel(
        kind: GlassKind.sidebar,
        child: SizedBox(width: 200, height: 40),
      ),
      seeThrough: true,
    );
    expect(find.byType(BackdropFilter), findsOneWidget);
  });

  testWidgets('浮层毛玻璃调到 0 时不做实时模糊', (tester) async {
    await pumpThemed(
      tester,
      const GlassPanel(
        kind: GlassKind.bar,
        child: SizedBox(width: 100, height: 40),
      ),
      settings: const AppearanceSettings(glassStrength: 0),
    );
    expect(find.byType(BackdropFilter), findsNothing);
  });

  testWidgets('AppSurface 带阴影、描边、高光时能正常绘制', (tester) async {
    await pumpThemed(
      tester,
      const AppSurface(
        radius: 14,
        color: Color(0x80FFFFFF),
        strokeColor: Color(0x14000000),
        highlightColor: Color(0x99FFFFFF),
        shadows: [
          BoxShadow(blurRadius: 24, offset: Offset(0, 8), spreadRadius: 1),
        ],
        clipContent: true,
        child: SizedBox(width: 120, height: 80),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(AppSurface)), const Size(120, 80));
  });
}
