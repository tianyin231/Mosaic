import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/app.dart';
import 'package:mosaic/app/commands/command_palette.dart';
import 'package:mosaic/app/module_list.dart';
import 'package:mosaic/app/router.dart';
import 'package:mosaic/core/services/settings/key_value_store.dart';
import 'package:mosaic/design/components/switch.dart';
import 'package:mosaic/modules/demo/demo_module.dart';
import 'package:mosaic/modules/demo/ui/controllers/demo_controllers.dart';
import 'package:mosaic/modules/demo/ui/pages/demo_item_page.dart';
import 'package:mosaic/modules/demo/ui/pages/demo_page.dart';
import 'package:mosaic/modules/home/home_module.dart';
import 'package:mosaic/modules/settings/settings_module.dart';
import 'package:mosaic/modules/settings/ui/pages/settings_page.dart';

import '../../helpers/app_harness.dart';
import '../settings/settings_harness.dart' show inRow;

/// 示例模块初始化、读初始化记录时会真的读写文件。widget 测试默认用假时钟，
/// 真正的文件读写不会自己完成，要用 runAsync 放行一下，再把界面画完。
/// 每一步读写（exists、read、write）都要放行一轮，所以多来几轮。
Future<void> settleIo(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pumpAndSettle();
  }
}

/// 某个页面里的（第一个）滚动区域：外壳的侧栏也能滚动，要指明是哪个
Finder scrollableIn(Finder page) =>
    find.descendant(of: page, matching: find.byType(Scrollable)).first;

void main() {
  Future<ProviderContainer> pumpApp(
    WidgetTester tester, {
    KeyValueStore? store,
    String? location,
  }) async {
    tester.view.physicalSize =
        const Size(1280, 900) * tester.view.devicePixelRatio;
    addTearDown(tester.view.resetPhysicalSize);
    final c = ProviderContainer(
      overrides: testAppOverrides(
        modules: const [HomeModule(), DemoModule(), SettingsModule()],
        store: store,
      ),
    );
    addTearDown(c.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: c, child: const MosaicApp()),
    );
    await settleIo(tester);
    if (location != null) {
      c.read(routerProvider).go(location);
      await settleIo(tester);
    }
    return c;
  }

  test('示例模块只在调试版的清单里', () {
    List<String> ids(bool demo) => [
      for (final m in builtInModules(includeDemo: demo)) m.id,
    ];
    expect(ids(true), contains('demo'));
    expect(ids(false), isNot(contains('demo')));
    // 测试跑的是调试模式
    expect(builtInModules().map((m) => m.id), contains('demo'));
  });

  testWidgets('主页：初始化记录有「这一次」；加一保存到设置，重启后还在', (tester) async {
    final store = MemoryKeyValueStore();
    await pumpApp(tester, store: store, location: '/demo');
    expect(find.byType(DemoPage), findsOneWidget);
    expect(find.text('这一次'), findsOneWidget);

    await tester.tap(find.text('加一'));
    await tester.pumpAndSettle();
    expect(find.text('1'), findsOneWidget);
    expect(store.get('demo.count'), 1);

    // 换一个新的 App（同一份设置）
    await tester.pumpWidget(const SizedBox());
    await pumpApp(tester, store: store, location: '/demo');
    expect(find.text('1'), findsOneWidget);
  });

  testWidgets('点条目进入详情页，返回按钮回到主页', (tester) async {
    await pumpApp(tester, location: '/demo');
    await tester.scrollUntilVisible(
      find.text('程序坞'),
      200,
      scrollable: scrollableIn(find.byType(DemoPage)),
    );
    await tester.tap(find.text('程序坞'));
    await tester.pumpAndSettle();
    expect(find.byType(DemoItemPage), findsOneWidget);
    expect(find.text('窄窗口和手机上的底部导航'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('返回'));
    await tester.pumpAndSettle();
    expect(find.byType(DemoItemPage), findsNothing);
    expect(find.byType(DemoPage), findsOneWidget);
  });

  testWidgets('不认识的条目 id：说明找不到', (tester) async {
    await pumpApp(tester, location: '/demo/item/nope');
    expect(find.text('找不到这个条目'), findsOneWidget);
  });

  testWidgets('Ctrl+Shift+D 计数加一，弹出轻提示', (tester) async {
    final c = await pumpApp(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyD);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    await tester.pump();
    expect(c.read(demoCounterProvider), 1);
    expect(find.text('计数：1'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 5));
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('命令面板能搜到条目，点结果打开详情', (tester) async {
    await pumpApp(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(CommandPalette),
        matching: find.byType(EditableText),
      ),
      'blur',
    );
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    await tester.tap(find.text('毛玻璃'));
    await tester.pumpAndSettle();
    expect(find.byType(CommandPalette), findsNothing);
    expect(find.byType(DemoItemPage), findsOneWidget);
    expect(find.text('浮层的半透明材质'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('首页小组件显示计数，点「加一」', (tester) async {
    final c = await pumpApp(tester);
    expect(find.text('示例计数'), findsOneWidget);
    expect(find.text('0'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('加一'));
    await tester.pumpAndSettle();
    expect(find.text('1'), findsOneWidget);
    expect(c.read(demoCounterProvider), 1);
  });

  testWidgets('「初始化时故意失败」：显示重试；关掉开关后重试成功', (tester) async {
    final store = MemoryKeyValueStore();
    await store.set('demo.failInit', true);
    final c = await pumpApp(tester, store: store, location: '/demo');
    expect(find.text('「示例」没能启动'), findsOneWidget);
    expect(find.byType(DemoPage), findsNothing);

    await c.read(demoFailInitProvider.notifier).set(false);
    await tester.tap(find.text('重试'));
    await settleIo(tester);
    expect(find.byType(DemoPage), findsOneWidget);
  });

  testWidgets('设置页的「示例」分区：开关写进设置', (tester) async {
    final store = MemoryKeyValueStore();
    await pumpApp(tester, store: store, location: '/settings');
    await tester.scrollUntilVisible(
      find.text('初始化时故意失败'),
      300,
      scrollable: scrollableIn(find.byType(SettingsPage)),
    );
    final toggle = inRow('初始化时故意失败', find.byType(AppSwitch));
    await tester.ensureVisible(toggle);
    await tester.pumpAndSettle();
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(store.get('demo.failInit'), isTrue);
  });
}
