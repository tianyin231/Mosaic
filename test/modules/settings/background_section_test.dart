import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/platform/window/desktop_window.dart';
import 'package:mosaic/core/services/background_image.dart';
import 'package:mosaic/design/components/image_cropper.dart';
import 'package:mosaic/design/components/segmented_control.dart';
import 'package:mosaic/design/components/slider.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/theme/appearance.dart';
import 'package:mosaic/design/tokens/backgrounds.dart';
import 'package:mosaic/modules/settings/data/image_picker.dart';
import 'package:mosaic/modules/settings/ui/sections/background_section.dart';

import '../../helpers/fake_desktop_window.dart';
import '../../helpers/images.dart';
import 'settings_harness.dart';

void main() {
  Future<void> showSection(WidgetTester tester) async {
    await tester.ensureVisible(find.byType(BackgroundSection));
    await tester.pumpAndSettle();
  }

  testWidgets('手机上：没有背景图时提示透明度不生效，选了预设后提示消失', (tester) async {
    final c = await pumpSettings(tester, size: const Size(800, 2000));
    await showSection(tester);
    expect(find.text('窗口材质'), findsNothing);
    expect(find.text('要先选一张背景图，透明度才会生效'), findsOneWidget);
    // 没有背景图时「背景图模糊」不能拖
    expect(
      tester
          .widget<AppSlider>(inRow('背景图模糊', find.byType(AppSlider)))
          .onChanged,
      isNull,
    );

    await tester.tap(find.text('极光'));
    await tester.pumpAndSettle();
    expect(c.read(appearanceProvider).background, AppBackground.aurora);
    expect(find.text('要先选一张背景图，透明度才会生效'), findsNothing);
    expect(
      tester
          .widget<AppSlider>(inRow('背景图模糊', find.byType(AppSlider)))
          .onChanged,
      isNotNull,
    );
    expect(
      tester.element(find.byType(BackgroundSection)).tokens.backdrop,
      WindowBackdrop.image,
    );
  });

  testWidgets('电脑上有「窗口材质」，提示文字不一样', (tester) async {
    final c = await pumpSettings(
      tester,
      size: const Size(1280, 2000),
      window: FakeDesktopWindow(supported: const {}),
    );
    await showSection(tester);
    expect(find.text('窗口材质'), findsOneWidget);
    expect(find.text('要先选窗口材质或背景图，透明度才会生效'), findsOneWidget);
    await tester.tap(find.text('云母'));
    await tester.pumpAndSettle();
    expect(c.read(appearanceProvider).windowMaterial.name, 'mica');
  });

  Future<void> pickAndWaitForCropper(
    WidgetTester tester,
    ProviderContainer c,
  ) async {
    await tester.runAsync(() async {
      await tester.tap(find.text('选择图片…'));
      // 等真正的解码做完、裁剪窗口出现
      for (var i = 0; i < 50; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        await tester.pump();
        if (find.byType(AppImageCropper).evaluate().isNotEmpty) break;
      }
    });
    await tester.pumpAndSettle();
  }

  testWidgets('选一张自己的图片：框选区域，保存、切到「我的图片」', (tester) async {
    final png = await tester.runAsync(() => makePng(64, 32));
    final c = await pumpSettings(
      tester,
      size: const Size(800, 2000),
      overrides: [pickImageProvider.overrideWithValue((_) async => png)],
    );
    await showSection(tester);
    expect(find.text('我的图片'), findsNothing);

    await pickAndWaitForCropper(tester, c);
    expect(find.byType(AppImageCropper), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.text('使用这个区域'));
      // 等裁剪、编码、写文件做完
      for (var i = 0; i < 50 && !c.read(backgroundImageProvider).exists; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();
    expect(c.read(backgroundImageProvider).exists, isTrue);
    expect(c.read(appearanceProvider).background, AppBackground.custom);
    expect(find.text('我的图片'), findsOneWidget);
  });

  testWidgets('在裁剪窗口里取消：什么都不保存', (tester) async {
    final png = await tester.runAsync(() => makePng(64, 32));
    final c = await pumpSettings(
      tester,
      size: const Size(800, 2000),
      overrides: [pickImageProvider.overrideWithValue((_) async => png)],
    );
    await showSection(tester);
    await pickAndWaitForCropper(tester, c);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(find.byType(AppImageCropper), findsNothing);
    expect(c.read(backgroundImageProvider).exists, isFalse);
    expect(c.read(appearanceProvider).background, AppBackground.none);
  });

  testWidgets('图片打不开：提示用户，设置不变', (tester) async {
    final c = await pumpSettings(
      tester,
      size: const Size(800, 2000),
      overrides: [
        pickImageProvider.overrideWithValue(
          (_) async => Uint8List.fromList([0, 1, 2, 3]),
        ),
      ],
    );
    await showSection(tester);
    await tester.runAsync(() async {
      await tester.tap(find.text('选择图片…'));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pump();
    expect(find.text('这张图片打不开，换一张试试'), findsOneWidget);
    expect(c.read(appearanceProvider).background, AppBackground.none);
    await tester.pumpAndSettle(const Duration(seconds: 3));
  });

  testWidgets('取消选择：什么都不变', (tester) async {
    final c = await pumpSettings(
      tester,
      size: const Size(800, 2000),
      overrides: [pickImageProvider.overrideWithValue((_) async => null)],
    );
    await showSection(tester);
    await tester.tap(find.text('选择图片…'));
    await tester.pumpAndSettle();
    expect(c.read(appearanceProvider).background, AppBackground.none);
    expect(c.read(backgroundImageProvider).exists, isFalse);
  });

  testWidgets('透明度显示成百分比', (tester) async {
    await pumpSettings(tester, size: const Size(800, 2000));
    await showSection(tester);
    expect(inRow('透明度', find.text('30%')), findsOneWidget);
  });

  testWidgets('有背景图时「窗口材质」变灰并说明', (tester) async {
    await pumpSettings(
      tester,
      size: const Size(1280, 2000),
      window: FakeDesktopWindow(),
    );
    await showSection(tester);
    const hint = '背景图盖住了桌面，窗口材质不起作用；背景图选「无」后恢复';
    SegmentedControl<WindowMaterial> materialControl() => tester.widget(
      inRow('窗口材质', find.byType(SegmentedControl<WindowMaterial>)),
    );
    expect(find.text(hint), findsNothing);
    expect(materialControl().onChanged, isNotNull);

    await tester.tap(find.text('暮色'));
    await tester.pumpAndSettle();
    expect(find.text(hint), findsOneWidget);
    expect(materialControl().onChanged, isNull);
  });
}
