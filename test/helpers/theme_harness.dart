import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/theme/app_theme.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/theme/appearance.dart';
import 'package:mosaic/l10n/l10n.dart';

/// 把组件放进带设计系统主题的 App 里测试。
///
/// - [size]：窗口大小（逻辑像素），默认 800 × 600
/// - [formFactor]：电脑档还是手机档
Future<void> pumpThemed(
  WidgetTester tester,
  Widget child, {
  Brightness brightness = Brightness.light,
  FormFactor formFactor = FormFactor.desktop,
  AppearanceSettings settings = const AppearanceSettings(),
  Size size = const Size(800, 600),
  WindowBackdrop backdrop = WindowBackdrop.solid,
}) async {
  tester.view.physicalSize = size * tester.view.devicePixelRatio;
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.build(
        brightness: brightness,
        settings: settings,
        formFactor: formFactor,
        backdrop: backdrop,
      ),
      locale: appSupportedLocales.first,
      supportedLocales: appSupportedLocales,
      localizationsDelegates: appLocalizationsDelegates,
      home: Scaffold(body: Center(child: child)),
    ),
  );
  // 主题变化有过渡动画，等它结束
  await tester.pumpAndSettle();
}

/// 模拟鼠标移到某个组件上（测试悬停状态）。
Future<TestGesture> hover(WidgetTester tester, Finder finder) async {
  final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await gesture.addPointer(location: Offset.zero);
  addTearDown(gesture.removePointer);
  await gesture.moveTo(tester.getCenter(finder));
  await tester.pumpAndSettle();
  return gesture;
}
