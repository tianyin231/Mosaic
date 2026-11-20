import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/app.dart';
import 'package:mosaic/design/components/switch.dart';

import '../helpers/app_harness.dart';

void main() {
  testWidgets('App 能启动，首页是组件预览', (tester) async {
    await tester.pumpWidget(
      ProviderScope(overrides: testAppOverrides(), child: const MosaicApp()),
    );
    await tester.pumpAndSettle();
    expect(find.text('组件预览'), findsOneWidget);
  });

  for (final size in const [Size(390, 844), Size(1280, 800)]) {
    testWidgets('组件预览在 ${size.width.toInt()} 宽的窗口里不报错，能滚到底', (tester) async {
      tester.view.physicalSize = size * tester.view.devicePixelRatio;
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(
        ProviderScope(overrides: testAppOverrides(), child: const MosaicApp()),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('在这里点右键（手机上长按）'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(AppSwitch), findsWidgets);
      // 文字不能是 Flutter 的「缺少样式」警示样式（黄色下划线）
      final style = DefaultTextStyle.of(tester.element(find.text('组件预览')))
          .style;
      expect(style.decoration, isNot(TextDecoration.underline));
      expect(style.fontFamily, 'Inter');
    });
  }
}
