import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/router.dart';
import 'package:mosaic/app/shell/side_nav.dart';
import 'package:mosaic/core/app_info.dart';
import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/core/module/module_layout.dart';
import 'package:mosaic/core/services/settings/key_value_store.dart';
import 'package:mosaic/design/components/switch.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/modules/home/home_module.dart';
import 'package:mosaic/modules/settings/settings_module.dart';
import 'package:mosaic/modules/settings/ui/pages/plugin_detail_page.dart';
import 'package:mosaic/modules/settings/ui/pages/plugins_page.dart';
import 'package:mosaic/modules/settings/ui/pages/settings_page.dart';
import 'package:mosaic/modules/settings/ui/widgets/plugin_list.dart';

import '../../helpers/fake_module.dart';
import 'settings_harness.dart';

/// 冒充脚本插件的假模块
class _ScriptModule extends FakeModule {
  _ScriptModule(super.id, {this.permissions = const {}});

  final Set<PluginPermission> permissions;

  @override
  String? description(BuildContext context) => '$id 的说明';

  @override
  PluginInfo get pluginInfo => PluginInfo(
    kind: PluginKind.script,
    version: '9.9.1',
    author: '小明',
    permissions: permissions,
  );
}

void main() {
  final desktop = TargetPlatformVariant.only(TargetPlatform.windows);

  List<FakeModule> fakes() => [
    FakeModule('base', canDisable: false),
    FakeModule('music'),
    FakeModule('files'),
  ];

  /// 打开设置 → 点「管理插件」
  Future<ProviderContainer> pump(
    WidgetTester tester, {
    KeyValueStore? store,
    Size size = const Size(1280, 1400),
    List<AppModule>? modules,
  }) async {
    final c = await pumpSettings(
      tester,
      store: store,
      size: size,
      modules: [
        const HomeModule(),
        ...(modules ?? fakes()),
        const SettingsModule(),
      ],
    );
    await tester.ensureVisible(find.text('管理插件'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('管理插件'));
    await tester.pumpAndSettle();
    return c;
  }

  Finder inPage(Finder f) =>
      find.descendant(of: find.byType(PluginsPage), matching: f);

  Finder inList(Finder f) =>
      find.descendant(of: find.byType(PluginList), matching: f);

  Finder inDetail(Finder f) =>
      find.descendant(of: find.byType(PluginDetailPage), matching: f);

  Future<void> openDetail(WidgetTester tester, String title) async {
    await tester.tap(inPage(find.text(title)));
    await tester.pumpAndSettle();
    expect(find.byType(PluginDetailPage), findsOneWidget);
  }

  /// 按住列表里第 [from] 行的把手，拖到第 [to] 行上面
  Future<void> dragUp(WidgetTester tester, int from, int to) async {
    final handles = inList(find.byIcon(AppIcons.dotsSixVertical));
    final start = tester.getCenter(handles.at(from));
    final target = tester.getCenter(handles.at(to)) - const Offset(0, 30);
    final gesture = await tester.startGesture(start);
    await tester.pump(const Duration(milliseconds: 50));
    for (var i = 1; i <= 5; i++) {
      await gesture.moveTo(Offset.lerp(start, target, i / 5)!);
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pump(const Duration(milliseconds: 500));
    await gesture.up();
    await tester.pumpAndSettle();
  }

  group('设置页的入口', () {
    testWidgets('显示几个插件、几个开着，不算首页、设置和隐藏的', (tester) async {
      await pumpSettings(
        tester,
        size: const Size(800, 2400),
        store: MemoryKeyValueStore({
          'shell.disabledModules': ['music'],
          'shell.hiddenModules': ['files'],
          'shell.moduleOrder': ['home', 'base', 'music', 'files', 'settings'],
        }),
        modules: [const HomeModule(), ...fakes(), const SettingsModule()],
      );
      expect(find.text('2 个插件，1 个开着'), findsOneWidget);
    });

    testWidgets('点进去，返回回到设置', (tester) async {
      await pump(tester);
      expect(find.byType(PluginsPage), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('返回'));
      await tester.pumpAndSettle();
      expect(find.byType(PluginsPage), findsNothing);
      expect(find.byType(SettingsPage), findsOneWidget);
    });
  });

  group('列表', () {
    testWidgets('首页、设置单独一组，没有开关；不能关的插件也没有开关', (tester) async {
      await pump(tester);
      expect(inList(find.text('首页')), findsNothing);
      expect(inList(find.text('设置')), findsNothing);
      expect(inPage(find.text('核心插件')), findsOneWidget);
      expect(inPage(find.text('首页')), findsOneWidget);
      expect(inPage(find.text('设置')), findsOneWidget);
      expect(inList(find.text('假模块 base')), findsOneWidget);
      expect(inPage(find.byType(AppSwitch)), findsNWidgets(2));
      // 没有隐藏的插件时不显示这一组
      expect(find.text('已隐藏'), findsNothing);
    });

    testWidgets('关掉插件：导航里消失，留在插件管理页，并且保存', (tester) async {
      final store = MemoryKeyValueStore();
      final c = await pump(tester, store: store);
      await tester.tap(find.bySemanticsLabel('启用假模块 music'));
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
      expect(find.byType(PluginsPage), findsOneWidget);
      expect(inList(find.text('假模块 music')), findsOneWidget);
    });

    testWidgets('开关后页面不重建，滚动位置还在', (tester) async {
      await pump(
        tester,
        size: const Size(1280, 500),
        modules: [for (var i = 0; i < 12; i++) FakeModule('m$i')],
      );
      final scrollable = find
          .descendant(
            of: find.byType(PluginsPage),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.drag(scrollable, const Offset(0, -200));
      await tester.pumpAndSettle();
      final before = tester.state<ScrollableState>(scrollable);
      final offset = before.position.pixels;
      expect(offset, greaterThan(0));
      await tester.tap(find.bySemanticsLabel('启用假模块 m5'));
      await tester.pumpAndSettle();
      expect(tester.state<ScrollableState>(scrollable), same(before));
      expect(before.position.pixels, offset);
    });

    testWidgets('按住把手拖动排序；固定的插件不动', (tester) async {
      final store = MemoryKeyValueStore();
      final c = await pump(tester, store: store);
      await dragUp(tester, 2, 0); // files 拖到 base 上面
      const expected = ['home', 'files', 'base', 'music', 'settings'];
      expect(c.read(moduleLayoutProvider).order, expected);
      expect(store.get('shell.moduleOrder'), expected);
      // 拖把手不会打开详情
      expect(find.byType(PluginDetailPage), findsNothing);
    }, variant: desktop);

    testWidgets('有隐藏的插件时也能拖动排序，隐藏的留在原来的位置', (tester) async {
      final c = await pump(
        tester,
        store: MemoryKeyValueStore({
          'shell.hiddenModules': ['music'],
        }),
      );
      expect(inList(find.text('假模块 music')), findsNothing);
      await dragUp(tester, 1, 0); // files 拖到 base 上面
      expect(c.read(moduleLayoutProvider).order, [
        'home',
        'files',
        'music',
        'base',
        'settings',
      ]);
      expect(c.read(moduleLayoutProvider).hidden, {'music'});
    }, variant: desktop);

    testWidgets(
      '「›」都在最右边一列，几组之间对齐；开关、按钮在它左边（UI-8）',
      (tester) async {
        await pump(
          tester,
          store: MemoryKeyValueStore({
            'shell.hiddenModules': ['files'],
          }),
        );
        final carets = inPage(find.byIcon(AppIcons.caretRight));
        // 能排序的 base、music，核心的首页、设置，隐藏的 files
        expect(carets, findsNWidgets(5));
        final xs = {
          for (var i = 0; i < 5; i++) tester.getCenter(carets.at(i)).dx,
        };
        expect(xs, hasLength(1));
        final toggle = inList(find.byType(AppSwitch));
        expect(tester.getTopRight(toggle).dx, lessThan(xs.single));
        final restore = inPage(find.text('恢复'));
        expect(tester.getTopRight(restore).dx, lessThan(xs.single));
        // 点「›」打开详情
        await tester.tap(carets.first);
        await tester.pumpAndSettle();
        expect(find.byType(PluginDetailPage), findsOneWidget);
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.android,
        TargetPlatform.windows,
      }),
    );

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

    testWidgets('手机：长按整行拖动，点一下打开详情', (tester) async {
      final c = await pump(tester, size: const Size(390, 1400));
      // 手机上没有把手（UI-8），上面的说明告诉用户长按拖
      expect(inList(find.byIcon(AppIcons.dotsSixVertical)), findsNothing);
      expect(find.textContaining('按住一行拖动排序'), findsOneWidget);
      final rows = inList(find.textContaining('假模块'));
      final start = tester.getCenter(rows.at(2));
      final target = tester.getCenter(rows.at(0)) - const Offset(0, 30);
      final gesture = await tester.startGesture(start);
      await tester.pump(const Duration(milliseconds: 700));
      for (var i = 1; i <= 5; i++) {
        await gesture.moveTo(Offset.lerp(start, target, i / 5)!);
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pump(const Duration(milliseconds: 500));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(c.read(moduleLayoutProvider).order[1], 'files');
      expect(find.byType(PluginDetailPage), findsNothing);
      await openDetail(tester, '假模块 music');
    });
  });

  group('隐藏和恢复', () {
    testWidgets('详情里隐藏：导航里没有了，同一个位置可以马上恢复', (tester) async {
      final store = MemoryKeyValueStore();
      final c = await pump(tester, store: store);
      await openDetail(tester, '假模块 music');
      await tester.tap(find.text('隐藏'));
      await tester.pumpAndSettle();
      expect(c.read(moduleLayoutProvider).hidden, {'music'});
      expect(store.get('shell.hiddenModules'), ['music']);
      expect(find.byType(PluginDetailPage), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(Sidebar),
          matching: find.text('假模块 music'),
        ),
        findsNothing,
      );
      await tester.tap(inDetail(find.text('恢复')));
      await tester.pumpAndSettle();
      expect(c.read(moduleLayoutProvider).hidden, isEmpty);
      expect(c.read(moduleLayoutProvider).isEnabled('music'), isTrue);
      expect(inDetail(find.text('隐藏')), findsOneWidget);
    });

    testWidgets('隐藏后返回列表：在「已隐藏」里', (tester) async {
      await pump(tester);
      await openDetail(tester, '假模块 music');
      await tester.tap(find.text('隐藏'));
      await tester.pumpAndSettle();
      await tester.tap(inDetail(find.bySemanticsLabel('返回')));
      await tester.pumpAndSettle();
      expect(find.byType(PluginDetailPage), findsNothing);
      expect(inList(find.text('假模块 music')), findsNothing);
      expect(inPage(find.text('已隐藏')), findsOneWidget);
      expect(inPage(find.text('假模块 music')), findsOneWidget);
    });

    testWidgets('在列表里恢复：回到原来的位置，并且打开', (tester) async {
      final c = await pump(
        tester,
        store: MemoryKeyValueStore({
          'shell.hiddenModules': ['music'],
        }),
      );
      await tester.tap(find.text('恢复'));
      await tester.pumpAndSettle();
      expect(c.read(moduleLayoutProvider).hidden, isEmpty);
      expect(c.read(moduleLayoutProvider).enabledOrder, [
        'home',
        'base',
        'music',
        'files',
        'settings',
      ]);
      expect(inList(find.text('假模块 music')), findsOneWidget);
      expect(find.text('已隐藏'), findsNothing);
    });

    testWidgets('隐藏的插件也能看详情；开关是关着的，打开它就不再隐藏', (tester) async {
      final c = await pump(
        tester,
        store: MemoryKeyValueStore({
          'shell.hiddenModules': ['music'],
        }),
      );
      await openDetail(tester, '假模块 music');
      final toggle = inDetail(find.byType(AppSwitch));
      expect(tester.widget<AppSwitch>(toggle).value, isFalse);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(c.read(moduleLayoutProvider).hidden, isEmpty);
      expect(c.read(moduleLayoutProvider).isEnabled('music'), isTrue);
      expect(inDetail(find.text('隐藏')), findsOneWidget);
    });

    testWidgets('全都隐藏了：提示在下面恢复', (tester) async {
      await pump(
        tester,
        modules: [FakeModule('music')],
        store: MemoryKeyValueStore({
          'shell.hiddenModules': ['music'],
        }),
      );
      expect(find.byType(PluginList), findsNothing);
      expect(find.text('插件都隐藏了，可以在下面恢复'), findsOneWidget);
    });
  });

  group('详情', () {
    testWidgets('原生插件：版本是 App 的版本，不显示权限；不会初始化插件', (tester) async {
      final music = FakeModule(
        'music',
        widgets: [
          HomeWidgetSpec(
            id: 'now',
            title: '正在播放',
            // 不然首页会先初始化它
            needsInit: false,
            builder: (_) => const SizedBox(),
          ),
        ],
        moduleCommands: [
          AppCommand(id: 'a', title: '下一首', icon: AppIcons.play, run: (_) {}),
          AppCommand(id: 'b', title: '上一首', icon: AppIcons.play, run: (_) {}),
        ],
      );
      await pump(tester, modules: [music]);
      await openDetail(tester, '假模块 music');
      expect(inDetail(find.text('原生插件')), findsOneWidget);
      expect(inDetail(find.text(AppInfo.version)), findsOneWidget);
      expect(inDetail(find.text(AppInfo.name)), findsOneWidget);
      expect(inDetail(find.text('权限')), findsNothing);
      expect(inDetail(find.text('页面')), findsOneWidget);
      expect(inDetail(find.text('正在播放')), findsOneWidget);
      expect(inDetail(find.text('下一首 · 上一首')), findsOneWidget);
      expect(inDetail(find.text('搜索')), findsNothing);
      expect(music.initCount, 0);
    });

    testWidgets('在详情里开关，留在详情页', (tester) async {
      final c = await pump(tester);
      await openDetail(tester, '假模块 files');
      await tester.tap(inDetail(find.byType(AppSwitch)));
      await tester.pumpAndSettle();
      expect(c.read(moduleLayoutProvider).isEnabled('files'), isFalse);
      expect(find.byType(PluginDetailPage), findsOneWidget);
      await tester.tap(inDetail(find.byType(AppSwitch)));
      await tester.pumpAndSettle();
      expect(c.read(moduleLayoutProvider).isEnabled('files'), isTrue);
    });

    testWidgets('核心插件：一直开着，没有开关，不能隐藏', (tester) async {
      await pump(tester);
      await openDetail(tester, '首页');
      expect(inDetail(find.text('核心插件，一直开着')), findsOneWidget);
      expect(inDetail(find.byType(AppSwitch)), findsNothing);
      expect(inDetail(find.text('隐藏')), findsNothing);
    });

    testWidgets('脚本插件：显示作者和权限，不用隐藏（以后是卸载）', (tester) async {
      await pump(
        tester,
        modules: [
          _ScriptModule(
            'notes',
            permissions: {PluginPermission.network, PluginPermission.storage},
          ),
        ],
      );
      await openDetail(tester, '假模块 notes');
      expect(inDetail(find.text('脚本插件')), findsOneWidget);
      expect(inDetail(find.text('9.9.1')), findsOneWidget);
      expect(inDetail(find.text('小明')), findsOneWidget);
      expect(inDetail(find.text('notes 的说明')), findsOneWidget);
      expect(
        tester.getTopLeft(inDetail(find.text('存储'))).dy,
        lessThan(tester.getTopLeft(inDetail(find.text('联网'))).dy),
      );
      expect(inDetail(find.text('隐藏')), findsNothing);
    });

    testWidgets('脚本插件没有申请权限时也说清楚', (tester) async {
      await pump(tester, modules: [_ScriptModule('notes')]);
      await openDetail(tester, '假模块 notes');
      expect(inDetail(find.text('没有申请权限')), findsOneWidget);
    });

    testWidgets('不认识的插件 id', (tester) async {
      final c = await pump(tester);
      c.read(routerProvider).go('/settings/plugins/nothere');
      await tester.pumpAndSettle();
      expect(inDetail(find.text('找不到这个插件')), findsOneWidget);
    });
  });
}
