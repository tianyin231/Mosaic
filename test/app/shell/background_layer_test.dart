import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/app.dart';
import 'package:mosaic/app/shell/background_layer.dart';
import 'package:mosaic/core/services/background_image.dart';
import 'package:mosaic/core/services/settings/key_value_store.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/theme/appearance.dart';
import 'package:mosaic/design/tokens/backgrounds.dart';

import '../../helpers/app_harness.dart';
import '../../helpers/fake_module.dart';

void main() {
  const size = Size(1200, 800);

  Future<ProviderContainer> pumpApp(
    WidgetTester tester, {
    AppearanceSettings appearance = const AppearanceSettings(),
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    final store = MemoryKeyValueStore();
    final c = ProviderContainer(
      overrides: testAppOverrides(modules: [FakeModule('music')], store: store),
    );
    addTearDown(c.dispose);
    await c.read(appearanceProvider.notifier).update((_) => appearance);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: c, child: const MosaicApp()),
    );
    await tester.pumpAndSettle();
    return c;
  }

  AppTokens tokens(WidgetTester tester) =>
      tester.element(find.text('组件预览')).tokens;

  ui.Image shownImage(WidgetTester tester) => tester
      .widget<RawImage>(
        find.descendant(
          of: find.byType(BackgroundLayer),
          matching: find.byType(RawImage),
        ),
      )
      .image!;

  test('什么时候算有背景图', () {
    const yes = BackgroundImageState(exists: true, version: 1);
    const no = BackgroundImageState(exists: false, version: 0);
    AppearanceSettings a(AppBackground b) => AppearanceSettings(background: b);
    expect(hasBackground(a(AppBackground.none), yes), isFalse);
    expect(hasBackground(a(AppBackground.aurora), no), isTrue);
    expect(hasBackground(a(AppBackground.dusk), no), isTrue);
    expect(hasBackground(a(AppBackground.custom), yes), isTrue);
    // 选了自己的图片但图片不见了：当作没有
    expect(hasBackground(a(AppBackground.custom), no), isFalse);
  });

  testWidgets('没有背景图时不画背景层', (tester) async {
    await pumpApp(tester);
    expect(find.byType(BackgroundLayer), findsNothing);
    expect(tokens(tester).backdrop, WindowBackdrop.solid);
  });

  testWidgets('选了预设：画背景，侧栏实时模糊，透明度生效', (tester) async {
    await pumpApp(
      tester,
      appearance: const AppearanceSettings(background: AppBackground.aurora),
    );
    expect(find.byType(BackgroundLayer), findsOneWidget);
    final t = tokens(tester);
    expect(t.backdrop, WindowBackdrop.image);
    expect(t.sidebarBlurs, isTrue);
    expect(t.colors.content.a, lessThan(1));
    // 第一次直接算完整分辨率
    expect(shownImage(tester).width, size.width);
  });

  testWidgets('选了自己的图片但图片不存在：和没有背景一样', (tester) async {
    await pumpApp(
      tester,
      appearance: const AppearanceSettings(background: AppBackground.custom),
    );
    expect(find.byType(BackgroundLayer), findsNothing);
    expect(tokens(tester).backdrop, WindowBackdrop.solid);
  });

  testWidgets('改模糊值时先显示低分辨率预览，停下后换成完整的', (tester) async {
    final c = await pumpApp(
      tester,
      appearance: const AppearanceSettings(background: AppBackground.dusk),
    );
    c
        .read(appearanceProvider.notifier)
        .preview((s) => s.copyWith(backgroundBlur: 30));
    await tester.pump();
    expect(
      shownImage(tester).width,
      (size.width * BackgroundLayer.previewScale).round(),
    );
    await tester.pump(BackgroundLayer.settleDelay);
    await tester.pump();
    expect(shownImage(tester).width, size.width);
  });

  test('renderBackground：居中裁剪铺满，按比例出图', () {
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawRect(
      const Rect.fromLTWH(0, 0, 400, 100),
      Paint()..color = const Color(0xFF000000),
    );
    final source = recorder.endRecording().toImageSync(400, 100);
    final full = renderBackground(source, const Size(300, 200), sigma: 10);
    expect((full.width, full.height), (300, 200));
    final preview = renderBackground(
      source,
      const Size(300, 200),
      sigma: 10,
      scale: 0.25,
    );
    expect((preview.width, preview.height), (75, 50));
    for (final i in [source, full, preview]) {
      i.dispose();
    }
  });
}
