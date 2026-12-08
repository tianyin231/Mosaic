import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/shell/dock.dart';
import 'package:mosaic/app/shell/side_nav.dart';
import 'package:mosaic/core/services/settings/key_value_store.dart';
import 'package:mosaic/design/components/color_swatch.dart';
import 'package:mosaic/design/components/segmented_control.dart';
import 'package:mosaic/design/components/slider.dart';
import 'package:mosaic/design/theme/appearance.dart';
import 'package:mosaic/design/tokens/accent_presets.dart';
import 'package:mosaic/design/tokens/controls.dart';
import 'package:mosaic/design/tokens/spacing.dart';

import '../../helpers/fake_desktop_window.dart';
import 'settings_harness.dart';

void main() {
  testWidgets('设置在侧栏最下面，和其他模块隔开', (tester) async {
    await pumpSettings(tester);
    final sidebar = find.byType(Sidebar);
    final settings = find.descendant(of: sidebar, matching: find.text('设置'));
    final music = find.descendant(
      of: sidebar,
      matching: find.text('假模块 music'),
    );
    expect(settings, findsOneWidget);
    // 设置贴着侧栏底部，音乐在上面的列表里
    expect(
      tester.getBottomLeft(sidebar).dy - tester.getCenter(settings).dy,
      lessThan(60),
    );
    expect(
      tester.getCenter(music).dy,
      lessThan(tester.getCenter(settings).dy - 100),
    );
  });

  testWidgets('手机布局下设置排在 Dock 最后，页面显示大标题', (tester) async {
    await pumpSettings(tester, size: const Size(390, 844));
    final dock = find.byType(Dock);
    final labels = find.descendant(of: dock, matching: find.byType(Text));
    expect(tester.widget<Text>(labels.last).data, '设置');
    // 大标题 + Dock 里的一个
    expect(find.text('设置'), findsNWidgets(2));
  });

  testWidgets('电脑上页面也有大标题（工具栏不写模块名，UI-2）', (tester) async {
    await pumpSettings(tester);
    // 侧栏一个 + 页面的大标题
    expect(find.text('设置'), findsNWidgets(2));
  });

  testWidgets('电脑窗口拖到很窄：放不下的控件挪到名字下面，不超出', (tester) async {
    await pumpSettings(tester, size: const Size(360, 800));
    expect(tester.takeException(), isNull);
    final label = tester.getRect(find.text('外观模式'));
    final control = tester.getRect(find.byType(SegmentedControl<ThemeMode>));
    expect(control.top, greaterThan(label.bottom));
    // 名字一行写得下（以前被挤成竖着一个字一行）
    expect(label.height, lessThan(label.width));
    // 拖宽：控件回到右边
    tester.view.physicalSize =
        const Size(1280, 900) * tester.view.devicePixelRatio;
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.byType(SegmentedControl<ThemeMode>)).left,
      greaterThan(tester.getRect(find.text('外观模式')).right),
    );
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('切换外观模式马上生效，并且保存', (tester) async {
    final store = MemoryKeyValueStore();
    final c = await pumpSettings(tester, store: store);
    await tester.tap(find.text('深色'));
    await tester.pumpAndSettle();
    expect(c.read(appearanceProvider).themeMode, ThemeMode.dark);
    expect(store.get('shell.${AppearanceStore.themeModeKey}'), 'dark');
  });

  testWidgets('点强调色色块换颜色', (tester) async {
    final c = await pumpSettings(tester);
    await tester.tap(find.bySemanticsLabel('强调色：绿'));
    await tester.pumpAndSettle();
    expect(c.read(appearanceProvider).accent, AccentPreset.green.color);
    expect(
      find.byType(AppColorSwatch),
      findsNWidgets(AccentPreset.values.length + 1), // 最后一个是「自定义」,
    );
  });

  testWidgets('拖滑块时实时预览，松手才保存', (tester) async {
    final store = MemoryKeyValueStore();
    final c = await pumpSettings(tester, store: store);
    final slider = inRow('浮层毛玻璃', find.byType(AppSlider));
    final box = tester.getRect(slider);
    final gesture = await tester.startGesture(
      box.centerLeft + const Offset(20, 0),
    );
    await gesture.moveBy(const Offset(40, 0));
    await tester.pump();
    final during = c.read(appearanceProvider).glassStrength;
    expect(during, isNot(60));
    expect(store.get('shell.${AppearanceStore.glassStrengthKey}'), isNull);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(store.get('shell.${AppearanceStore.glassStrengthKey}'), during);
  });

  testWidgets('圆角大小显示成百分比', (tester) async {
    await pumpSettings(tester);
    expect(inRow('圆角大小', find.text('100%')), findsOneWidget);
  });

  testWidgets('切换界面密度', (tester) async {
    final c = await pumpSettings(tester);
    await tester.tap(find.text('紧凑'));
    await tester.pumpAndSettle();
    expect(c.read(appearanceProvider).density, UiDensity.compact);
  });

  group('窗口按钮', () {
    testWidgets('手机上（没有窗口）不显示', (tester) async {
      await pumpSettings(tester);
      expect(find.text('窗口按钮'), findsNothing);
    });

    testWidgets('Windows 上显示，可以切换', (tester) async {
      final c = await pumpSettings(tester, window: FakeDesktopWindow());
      expect(find.text('窗口按钮'), findsOneWidget);
      await tester.tap(find.text('Windows 原生'));
      await tester.pumpAndSettle();
      expect(
        c.read(appearanceProvider).windowControls,
        WindowControlsStyle.windows,
      );
    });

    testWidgets('macOS（系统自己画红绿灯）上不显示', (tester) async {
      await pumpSettings(
        tester,
        window: FakeDesktopWindow(usesNativeButtons: true),
      );
      expect(find.text('窗口按钮'), findsNothing);
    });
  });

  testWidgets('手机档：滑块在名字下面', (tester) async {
    // 测试环境默认是安卓（手机档）
    await pumpSettings(tester);
    final slider = tester.getRect(inRow('浮层毛玻璃', find.byType(AppSlider)));
    final label = tester.getRect(find.text('浮层毛玻璃'));
    expect(slider.top, greaterThan(label.bottom));
  });

  testWidgets('电脑档：滑块在名字右边', (tester) async {
    await pumpSettings(tester);
    final slider = tester.getRect(inRow('浮层毛玻璃', find.byType(AppSlider)));
    final label = tester.getRect(find.text('浮层毛玻璃'));
    expect(slider.left, greaterThan(label.right));
    expect(slider.width, closeTo(ControlSizes.sliderWidth, 0.01));
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('自定义强调色：输入色号，点「使用这个颜色」', (tester) async {
    final c = await pumpSettings(tester);
    await tester.tap(find.bySemanticsLabel('自定义强调色'));
    await tester.pumpAndSettle();
    expect(find.text('自定义强调色'), findsOneWidget);
    await tester.enterText(find.byType(EditableText), '#12ab34');
    await tester.pumpAndSettle();
    await tester.tap(find.text('使用这个颜色'));
    await tester.pumpAndSettle();
    expect(c.read(appearanceProvider).accent, const Color(0xFF12AB34));
  });

  testWidgets('自定义强调色：取消时不变', (tester) async {
    final c = await pumpSettings(tester);
    await tester.tap(find.bySemanticsLabel('自定义强调色'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), '#12ab34');
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(c.read(appearanceProvider).accent, AppearanceSettings.defaultAccent);
  });
}
