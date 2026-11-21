import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/app.dart';
import 'package:mosaic/app/router.dart';
import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/core/platform/window/desktop_window.dart';
import 'package:mosaic/core/services/settings/key_value_store.dart';
import 'package:mosaic/modules/home/home_module.dart';
import 'package:mosaic/modules/settings/settings_module.dart';

import '../../helpers/app_harness.dart';
import '../../helpers/fake_module.dart';

/// 启动整个 App（首页 + 一个假模块 + 设置模块），打开设置页。
Future<ProviderContainer> pumpSettings(
  WidgetTester tester, {
  Size size = const Size(1280, 900),
  DesktopWindow? window,
  KeyValueStore? store,
  List<AppModule>? modules,
  List<Override> overrides = const [],
}) async {
  tester.view.physicalSize = size * tester.view.devicePixelRatio;
  addTearDown(tester.view.resetPhysicalSize);
  final c = ProviderContainer(
    overrides: [
      ...testAppOverrides(
        modules:
            modules ??
            [const HomeModule(), FakeModule('music'), const SettingsModule()],
        store: store,
      ),
      desktopWindowProvider.overrideWithValue(window),
      ...overrides,
    ],
  );
  addTearDown(c.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: c, child: const MosaicApp()),
  );
  await tester.pumpAndSettle();
  c.read(routerProvider).go('/settings');
  await tester.pumpAndSettle();
  return c;
}

/// 找到某个设置行里的控件（比如「外观模式」那一行的分段控件）。
Finder inRow(String label, Finder control) => find.descendant(
  of: find.ancestor(
    of: find.text(label),
    matching: find.byWidgetPredicate(
      (w) => w.runtimeType.toString() == 'SettingsRow',
    ),
  ),
  matching: control,
);
