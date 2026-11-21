import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/shell/side_nav.dart';
import 'package:mosaic/core/module/module_layout.dart';
import 'package:mosaic/core/services/settings/key_value_store.dart';
import 'package:mosaic/design/components/switch.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/modules/home/home_module.dart';
import 'package:mosaic/modules/settings/settings_module.dart';
import 'package:mosaic/modules/settings/ui/sections/modules_section.dart';

import '../../helpers/fake_module.dart';
import 'settings_harness.dart';

void main() {
  List<FakeModule> fakes() => [
    FakeModule('base', canDisable: false),
    FakeModule('music'),
    FakeModule('files'),
  ];

  Future<ProviderContainer> pump(
    WidgetTester tester, {
    KeyValueStore? store,
  }) async {
    final c = await pumpSettings(
      tester,
      store: store,
      size: const Size(1280, 1400),
      modules: [const HomeModule(), ...fakes(), const SettingsModule()],
    );
    await tester.ensureVisible(find.byType(ModulesSection));
    await tester.pumpAndSettle();
    return c;
  }

  Finder inSection(Finder f) =>
      find.descendant(of: find.byType(ModulesSection), matching: f);

  testWidgets('列出所有模块（不含首页、设置），核心模块没有开关', (tester) async {
    await pump(tester);
    expect(inSection(find.text('首页')), findsNothing);
    expect(inSection(find.text('假模块 base')), findsOneWidget);
    expect(inSection(find.text('假模块 music')), findsOneWidget);
    expect(inSection(find.text('设置')), findsNothing);
    expect(inSection(find.byType(AppSwitch)), findsNWidgets(2));
  });

  testWidgets('关掉模块：导航里消失，并且保存', (tester) async {
    final store = MemoryKeyValueStore();
    final c = await pump(tester, store: store);
    await tester.tap(find.bySemanticsLabel('假模块 music模块'));
    await tester.pumpAndSettle();
    expect(c.read(moduleLayoutProvider).isEnabled('music'), isFalse);
    expect(store.get('shell.disabledModules'), ['music']);
    expect(
      find.descendant(
        of: find.byType(Sidebar),
        matching: find.text('假模块 music'),
      ),
      findsNothing,
    );
  });

  testWidgets('按住把手拖动排序，设置始终在最后', (tester) async {
    final store = MemoryKeyValueStore();
    final c = await pump(tester, store: store);
    final handles = inSection(find.byIcon(AppIcons.dotsSixVertical));
    final from = tester.getCenter(handles.at(2)); // files
    final to = tester.getCenter(handles.at(0)); // 拖到 core 上面
    final gesture = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 50));
    // 分几步拖到第一行的上半部分
    final target = to - const Offset(0, 30);
    for (var i = 1; i <= 5; i++) {
      await gesture.moveTo(Offset.lerp(from, target, i / 5)!);
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pump(const Duration(milliseconds: 500));
    await gesture.up();
    await tester.pumpAndSettle();
    // 固定位置的模块（首页、设置）排在最后，不影响导航
    expect(c.read(moduleLayoutProvider).order, [
      'files',
      'base',
      'music',
      'home',
      'settings',
    ]);
    expect(store.get('shell.moduleOrder'), [
      'files',
      'base',
      'music',
      'home',
      'settings',
    ]);
  });

  testWidgets('读屏可以用「上移」「下移」排序', (tester) async {
    final handle = tester.ensureSemantics();
    final c = await pump(tester);
    final musicRow = find.semantics.byPredicate(
      (node) =>
          node.label.contains('假模块 music') &&
          node.getSemanticsData().hasAction(SemanticsAction.customAction),
    );
    tester.semantics.customAction(
      musicRow,
      const CustomSemanticsAction(label: '上移'),
    );
    await tester.pumpAndSettle();
    expect(
      c.read(moduleLayoutProvider).order.where((id) => id != 'home').take(2),
      ['music', 'base'],
    );
    handle.dispose();
  });
}
