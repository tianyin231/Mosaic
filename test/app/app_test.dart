import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/app.dart';
import 'package:mosaic/app/dev/gallery_page.dart';
import 'package:mosaic/app/module_list.dart';
import 'package:mosaic/app/router.dart';
import 'package:mosaic/app/shell/dock.dart';
import 'package:mosaic/core/dev/dev_tools.dart';
import 'package:mosaic/design/components/switch.dart';
import 'package:mosaic/modules/home/ui/pages/home_page.dart';
import 'package:mosaic/modules/settings/ui/pages/settings_page.dart';

import '../helpers/app_harness.dart';

void main() {
  Future<void> pumpRealApp(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...testAppOverrides(modules: builtInModules()),
          devToolsProvider.overrideWithValue([
            DevTool(label: '组件预览', builder: (_) => const GalleryPage()),
          ]),
        ],
        child: const MosaicApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('用真正的模块清单启动，第一页是首页', (tester) async {
    await pumpRealApp(tester);
    expect(find.byType(HomePage), findsOneWidget);
  });

  testWidgets('手机：常用的几个都在底栏上，不用点「更多」（UI-1）', (tester) async {
    tester.view.physicalSize =
        const Size(390, 844) * tester.view.devicePixelRatio;
    addTearDown(tester.view.resetPhysicalSize);
    await pumpRealApp(tester);
    final dock = find.byType(Dock);
    for (final label in ['首页', '音乐', '文件', '密码', '设置']) {
      expect(
        find.descendant(of: dock, matching: find.text(label)),
        findsOneWidget,
        reason: label,
      );
    }
    expect(find.descendant(of: dock, matching: find.text('更多')), findsNothing);
  });

  for (final size in const [Size(390, 844), Size(1280, 800)]) {
    testWidgets('从设置打开组件预览：${size.width.toInt()} 宽的窗口里不报错，能滚到底', (
      tester,
    ) async {
      tester.view.physicalSize = size * tester.view.devicePixelRatio;
      addTearDown(tester.view.resetPhysicalSize);
      await pumpRealApp(tester);
      final router = ProviderScope.containerOf(
        tester.element(find.byType(HomePage)),
      ).read(routerProvider);
      router.go('/settings');
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('组件预览（开发用）'),
        300,
        scrollable: find
            .descendant(
              of: find.byType(SettingsPage),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('组件预览（开发用）'));
      await tester.pumpAndSettle();
      expect(find.byType(GalleryPage), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('在这里点右键（手机上长按）'),
        300,
        scrollable: find
            .descendant(
              of: find.byType(GalleryPage),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(AppSwitch), findsWidgets);
      // 文字不能是 Flutter 的「缺少样式」警示样式（黄色下划线）
      final style = DefaultTextStyle.of(
        tester.element(find.text('在这里点右键（手机上长按）')),
      ).style;
      expect(style.decoration, isNot(TextDecoration.underline));
      expect(style.fontFamily, 'Inter');
    });
  }
}
