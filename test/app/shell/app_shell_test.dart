import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/app.dart';
import 'package:mosaic/app/router.dart';
import 'package:mosaic/app/shell/branch_switcher.dart';
import 'package:mosaic/app/shell/dock.dart';
import 'package:mosaic/app/shell/side_nav.dart';
import 'package:mosaic/core/module/module_layout.dart';
import 'package:mosaic/core/services/settings/key_value_store.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/modules/home/home_module.dart';

import '../../helpers/app_harness.dart';
import '../../helpers/fake_module.dart';

void main() {
  Future<ProviderContainer> pumpShell(
    WidgetTester tester, {
    required Size size,
    List<String> ids = const ['music', 'files'],
    KeyValueStore? store,
  }) async {
    tester.view.physicalSize = size * tester.view.devicePixelRatio;
    addTearDown(tester.view.resetPhysicalSize);
    final container = ProviderContainer(
      overrides: testAppOverrides(
        modules: [const HomeModule(), for (final id in ids) FakeModule(id)],
        store: store,
      ),
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const MosaicApp()),
    );
    await tester.pumpAndSettle();
    return container;
  }

  /// 导航里（侧栏、图标侧栏、Dock）的文字。首页的「快捷入口」里也有模块名，要排除掉
  Finder inNav(String text) => find.descendant(
    of: find.byWidgetPredicate(
      (w) => w is Sidebar || w is NavRail || w is Dock,
    ),
    matching: find.text(text),
  );

  Future<void> resize(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size * tester.view.devicePixelRatio;
    await tester.pumpAndSettle();
  }

  group('按窗口宽度选导航方式', () {
    testWidgets('宽 ≥ 1000：完整侧栏', (tester) async {
      await pumpShell(tester, size: const Size(1280, 800));
      expect(find.byType(Sidebar), findsOneWidget);
      expect(find.byType(NavRail), findsNothing);
      expect(find.byType(Dock), findsNothing);
      expect(inNav('假模块 music'), findsOneWidget);
    });

    testWidgets('600–1000：图标侧栏', (tester) async {
      await pumpShell(tester, size: const Size(800, 700));
      expect(find.byType(NavRail), findsOneWidget);
      expect(find.byType(Sidebar), findsNothing);
    });

    testWidgets('< 600：底部 Dock', (tester) async {
      await pumpShell(tester, size: const Size(390, 844));
      expect(find.byType(Dock), findsOneWidget);
      expect(find.byType(Sidebar), findsNothing);
    });
  });

  testWidgets('点侧栏切换模块；工具栏不写模块名，侧栏也没有「插件」小标题（UI-2）', (tester) async {
    await pumpShell(tester, size: const Size(1280, 800));
    await tester.tap(inNav('假模块 files'));
    await tester.pumpAndSettle();
    expect(find.text('files 的页面'), findsOneWidget);
    // 只有侧栏里一个（首页的快捷入口已经切走看不见了）：页面自己写标题，工具栏再写一遍就重复了
    expect(find.text('假模块 files'), findsOneWidget);
    expect(inNav('插件'), findsNothing);
  });

  testWidgets('点 Dock 切换模块', (tester) async {
    await pumpShell(tester, size: const Size(390, 844));
    await tester.tap(find.bySemanticsLabel('假模块 music'));
    await tester.pumpAndSettle();
    expect(find.text('music 的页面'), findsOneWidget);
  });

  testWidgets('入口超过 5 个时，Dock 把后面的收进「更多」', (tester) async {
    await pumpShell(
      tester,
      size: const Size(390, 844),
      ids: const ['a', 'b', 'c', 'd', 'e'],
    );
    // 首页 + 5 个模块 = 6 个：显示前 4 个 + 更多
    expect(find.text('更多'), findsOneWidget);
    expect(inNav('假模块 d'), findsNothing);

    await tester.tap(find.text('更多'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('假模块 e').last); // 菜单在最上面（首页快捷入口里也有一个）
    await tester.pumpAndSettle();
    expect(find.text('e 的页面'), findsOneWidget);
  });

  testWidgets('窗口很窄（电脑拖到最窄、手机分屏）：Dock 的入口一起变窄，不超出', (tester) async {
    // 电脑窗口最小 360 宽，去掉边框和 Dock 两边的空隙后放不下 5 个 62 宽的入口（用户报的）
    await pumpShell(
      tester,
      size: const Size(320, 700),
      ids: const ['a', 'b', 'c', 'd', 'e'],
    );
    expect(tester.takeException(), isNull);
    final dock = tester.getRect(find.byType(Dock));
    expect(dock.left, greaterThanOrEqualTo(0));
    expect(dock.right, lessThanOrEqualTo(320));
    expect(find.text('更多'), findsOneWidget);
    // 还点得到
    await tester.tap(inNav('假模块 a'));
    await tester.pumpAndSettle();
    expect(find.text('a 的页面'), findsOneWidget);
  });

  testWidgets('关掉的模块从导航里消失', (tester) async {
    final c = await pumpShell(tester, size: const Size(1280, 800));
    await c.read(moduleLayoutProvider.notifier).setEnabled('music', false);
    await tester.pumpAndSettle();
    expect(find.text('假模块 music'), findsNothing); // 导航和快捷入口里都没有了
    expect(inNav('假模块 files'), findsOneWidget);
  });

  testWidgets('切走再切回来，模块停在原来的页面；再点一次当前模块回到第一页', (tester) async {
    final c = await pumpShell(tester, size: const Size(1280, 800));
    c.read(routerProvider).go('/music/detail');
    await tester.pumpAndSettle();
    expect(find.text('music 的详情'), findsOneWidget);

    await tester.tap(find.text('首页'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('假模块 music').first);
    await tester.pumpAndSettle();
    expect(find.text('music 的详情'), findsOneWidget);

    await tester.tap(find.text('假模块 music').first);
    await tester.pumpAndSettle();
    expect(find.text('music 的页面'), findsOneWidget);
  });

  testWidgets('窗口拖窄变成 Dock 时，当前页面不变', (tester) async {
    final c = await pumpShell(tester, size: const Size(1280, 800));
    c.read(routerProvider).go('/music/detail');
    await tester.pumpAndSettle();

    await resize(tester, const Size(390, 844));
    expect(find.byType(Dock), findsOneWidget);
    expect(find.text('music 的详情'), findsOneWidget);
  });

  testWidgets('拖动侧栏右边缘改宽度，限制在 200–280，松手后保存', (tester) async {
    final store = MemoryKeyValueStore();
    await pumpShell(tester, size: const Size(1280, 800), store: store);
    final sidebar = find.byType(Sidebar);
    expect(tester.getSize(sidebar).width, 220);

    final edge = tester.getTopRight(sidebar) + const Offset(-2, 300);
    await tester.dragFrom(edge, const Offset(40, 0));
    await tester.pumpAndSettle();
    expect(tester.getSize(sidebar).width, closeTo(260, 1));

    await tester.dragFrom(
      tester.getTopRight(sidebar) + const Offset(-2, 300),
      const Offset(200, 0),
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(sidebar).width, 280);
    expect(store.get('shell.sidebarWidth'), 280);
  });

  testWidgets('内容区底色由外壳画一整块：在切换动画外面，页面里没有第二层', (tester) async {
    await pumpShell(tester, size: const Size(1280, 800));
    final content = tester
        .element(find.byType(BranchSwitcher))
        .tokens
        .colors
        .content;
    bool isContent(Widget w) => w is ColoredBox && w.color == content;
    expect(
      find.ancestor(
        of: find.byType(BranchSwitcher),
        matching: find.byWidgetPredicate(isContent),
      ),
      findsWidgets, // 窗口不透明时最底层的颜色和内容区底色一样，所以可能有两个
    );
    // 切换模块的动画进行到一半时，页面里也没有底色
    await tester.tap(inNav('假模块 music'));
    await tester.pump(const Duration(milliseconds: 50));
    expect(
      find.descendant(
        of: find.byType(BranchSwitcher),
        matching: find.byWidgetPredicate(isContent),
      ),
      findsNothing,
    );
    await tester.pumpAndSettle();
  });

  testWidgets('首页固定在导航最上面，用户怎么排序都不变', (tester) async {
    final c = await pumpShell(tester, size: const Size(1280, 800));
    // 把首页排到最后也没用
    await c.read(moduleLayoutProvider.notifier).setOrder([
      'music',
      'files',
      'home',
    ]);
    await tester.pumpAndSettle();
    final sidebar = find.byType(Sidebar);
    double y(String text) => tester
        .getCenter(find.descendant(of: sidebar, matching: find.text(text)))
        .dy;
    expect(y('首页'), lessThan(y('假模块 music')));
    expect(y('假模块 music'), lessThan(y('假模块 files')));
  });
}
