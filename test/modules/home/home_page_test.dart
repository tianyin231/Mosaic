import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/app.dart';
import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/core/module/module_layout.dart';
import 'package:mosaic/design/components/empty_state.dart';
import 'package:mosaic/design/components/home_widget_card.dart';
import 'package:mosaic/modules/home/home_module.dart';
import 'package:mosaic/modules/home/ui/pages/home_page.dart';

import '../../helpers/app_harness.dart';
import '../../helpers/fake_module.dart';

HomeWidgetSpec card(
  String id, {
  HomeWidgetSize size = HomeWidgetSize.small,
  bool needsInit = false,
  double height = 40,
}) => HomeWidgetSpec(
  id: id,
  title: '小组件 $id',
  size: size,
  needsInit: needsInit,
  builder: (_) => HomeWidgetCard(
    title: '小组件 $id',
    child: SizedBox(height: height),
  ),
);

void main() {
  Future<ProviderContainer> pumpHome(
    WidgetTester tester, {
    required List<AppModule> modules,
    Size size = const Size(1280, 900),
  }) async {
    tester.view.physicalSize = size * tester.view.devicePixelRatio;
    addTearDown(tester.view.resetPhysicalSize);
    final c = ProviderContainer(
      overrides: [
        ...testAppOverrides(modules: [const HomeModule(), ...modules]),
        homeClockProvider.overrideWithValue(
          () => DateTime(2026, 11, 20, 9, 30),
        ),
      ],
    );
    addTearDown(c.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: c, child: const MosaicApp()),
    );
    await tester.pumpAndSettle();
    return c;
  }

  Rect rectOf(WidgetTester tester, String title) => tester.getRect(
    find.ancestor(of: find.text(title), matching: find.byType(HomeWidgetCard)),
  );

  testWidgets('问候语和日期', (tester) async {
    await pumpHome(tester, modules: []);
    expect(find.text('早上好'), findsOneWidget);
    expect(find.text('11 月 20 日 · 星期五'), findsOneWidget);
  });

  testWidgets('只有首页和设置这种固定的模块时：没有小组件，显示空状态', (tester) async {
    await pumpHome(tester, modules: []);
    expect(find.byType(EmptyState), findsOneWidget);
  });

  testWidgets('首页自己不带小组件：模块都没放小组件时是空状态（以前的「快捷入口」和导航重复，UI-4）', (tester) async {
    await pumpHome(tester, modules: [FakeModule('music'), FakeModule('files')]);
    expect(find.byType(EmptyState), findsOneWidget);
    expect(find.byType(HomeWidgetCard), findsNothing);
    expect(find.text('快捷入口'), findsNothing);
  });

  testWidgets('三列：宽的占两列，一行里一样高；一行没排满时宽的占满', (tester) async {
    await pumpHome(
      tester,
      modules: [
        FakeModule(
          'music',
          widgets: [
            card('w', size: HomeWidgetSize.wide),
            card('a', height: 120),
            card('b', size: HomeWidgetSize.wide),
          ],
        ),
      ],
    );
    // 第一行：w（宽）+ a；第二行：b（宽，这一行只有它，放宽占满整行，UI-2）
    final w = rectOf(tester, '小组件 w');
    final a = rectOf(tester, '小组件 a');
    final b = rectOf(tester, '小组件 b');
    expect(a.top, closeTo(w.top, 0.5));
    expect(a.height, closeTo(w.height, 0.5));
    expect(w.width, greaterThan(a.width * 1.9));
    expect(b.top, greaterThan(a.bottom));
    expect(b.left, closeTo(w.left, 0.5));
    expect(b.right, closeTo(a.right, 0.5));
  });

  testWidgets('窄 + 宽：三列时并排；两列时窄的占满第一行（UI-4 小组件墙）', (tester) async {
    final modules = [
      FakeModule(
        'music',
        widgets: [
          card('n'),
          card('f', size: HomeWidgetSize.wide),
        ],
      ),
    ];
    await pumpHome(tester, modules: modules);
    var n = rectOf(tester, '小组件 n');
    var f = rectOf(tester, '小组件 f');
    expect(f.top, closeTo(n.top, 0.5));
    expect(f.left, greaterThan(n.right));
    expect(f.width, greaterThan(n.width * 1.9));

    // 820 宽的电脑窗口（图标侧栏）：内容区两列
    tester.view.physicalSize =
        const Size(820, 900) * tester.view.devicePixelRatio;
    await tester.pumpAndSettle();
    n = rectOf(tester, '小组件 n');
    f = rectOf(tester, '小组件 f');
    expect(f.top, greaterThan(n.bottom));
    expect(n.left, closeTo(f.left, 0.5));
    expect(n.right, closeTo(f.right, 0.5));
  });

  testWidgets('手机宽度只有一列，宽的也占满', (tester) async {
    await pumpHome(
      tester,
      size: const Size(390, 844),
      modules: [
        FakeModule(
          'music',
          widgets: [
            card('a'),
            card('b', size: HomeWidgetSize.wide),
          ],
        ),
      ],
    );
    final a = rectOf(tester, '小组件 a');
    final b = rectOf(tester, '小组件 b');
    expect(a.width, closeTo(b.width, 0.5));
    expect(b.top, greaterThan(a.bottom));
  });

  testWidgets('模块关掉后它的小组件消失', (tester) async {
    final c = await pumpHome(
      tester,
      modules: [
        FakeModule('music', widgets: [card('a')]),
        FakeModule('files'),
      ],
    );
    expect(find.text('小组件 a'), findsOneWidget);
    await c.read(moduleLayoutProvider.notifier).setEnabled('music', false);
    await tester.pumpAndSettle();
    expect(find.text('小组件 a'), findsNothing);
  });

  testWidgets('需要初始化的小组件：先初始化模块；失败时可以重试', (tester) async {
    final music = FakeModule(
      'music',
      failInitTimes: 1,
      widgets: [card('a', needsInit: true)],
    );
    await pumpHome(tester, modules: [music]);
    expect(music.initCount, 1);
    expect(find.text('没能加载'), findsOneWidget);

    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(music.initCount, 2);
    expect(find.text('没能加载'), findsNothing);
    expect(find.text('小组件 a'), findsOneWidget);
  });

  testWidgets('不需要初始化的小组件不会触发模块初始化', (tester) async {
    final music = FakeModule('music', widgets: [card('a')]);
    await pumpHome(tester, modules: [music]);
    expect(music.initCount, 0);
  });

  testWidgets('一个小组件出错，只有它自己显示出错', (tester) async {
    await pumpHome(
      tester,
      modules: [
        FakeModule(
          'music',
          widgets: [
            HomeWidgetSpec(
              id: 'broken',
              title: '坏掉的',
              needsInit: false,
              builder: (_) => throw StateError('故意的'),
            ),
            card('ok'),
          ],
        ),
      ],
    );
    expect(find.text('这个小组件出错了'), findsOneWidget);
    expect(find.text('小组件 ok'), findsOneWidget);
  });
}
