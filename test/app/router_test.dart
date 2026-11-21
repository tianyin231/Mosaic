import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/app/app.dart';
import 'package:mosaic/app/router.dart';
import 'package:mosaic/core/module/module_layout.dart';
import 'package:mosaic/modules/home/home_module.dart';
import 'package:mosaic/modules/home/ui/pages/home_page.dart';

import '../helpers/app_harness.dart';
import '../helpers/fake_module.dart';

void main() {
  Future<ProviderContainer> pumpApp(
    WidgetTester tester,
    List<FakeModule> modules,
  ) async {
    final container = ProviderContainer(
      overrides: testAppOverrides(modules: [const HomeModule(), ...modules]),
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const MosaicApp()),
    );
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('进入模块页面时才初始化模块', (tester) async {
    final music = FakeModule('music');
    final c = await pumpApp(tester, [music]);
    expect(music.initCount, 0);

    c.read(routerProvider).go('/music/detail');
    await tester.pumpAndSettle();
    expect(find.text('music 的详情'), findsOneWidget);
    expect(music.initCount, 1);
  });

  testWidgets('被关掉的模块，它的页面会被重定向到首页', (tester) async {
    final music = FakeModule('music');
    final c = await pumpApp(tester, [music]);
    await c.read(moduleLayoutProvider.notifier).setEnabled('music', false);

    c.read(routerProvider).go('/music');
    await tester.pumpAndSettle();
    expect(find.text('music 的页面'), findsNothing);
    expect(find.byType(HomePage), findsOneWidget);
  });

  testWidgets('正在看的模块被关掉时，自动回到首页', (tester) async {
    final music = FakeModule('music');
    final c = await pumpApp(tester, [music]);
    c.read(routerProvider).go('/music');
    await tester.pumpAndSettle();
    expect(find.text('music 的页面'), findsOneWidget);

    await c.read(moduleLayoutProvider.notifier).setEnabled('music', false);
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);
  });

  testWidgets('模块初始化失败时显示出错页面，点「重试」可以恢复', (tester) async {
    final music = FakeModule('music', failInitTimes: 1);
    final c = await pumpApp(tester, [music]);
    c.read(routerProvider).go('/music');
    await tester.pumpAndSettle();
    expect(find.text('「假模块 music」没能启动'), findsOneWidget);

    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(find.text('music 的页面'), findsOneWidget);
  });

  testWidgets('打开 / 时去首页；没有首页时去第一个模块', (tester) async {
    final c = await pumpApp(tester, [FakeModule('music')]);
    c.read(routerProvider).go('/');
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);
  });
}
