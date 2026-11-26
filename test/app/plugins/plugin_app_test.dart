import 'dart:io';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/app.dart';
import 'package:mosaic/app/commands/command_palette.dart';
import 'package:mosaic/app/plugins/plugin_module.dart';
import 'package:mosaic/app/plugins/plugin_store.dart';
import 'package:mosaic/app/router.dart';
import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/modules/home/home_module.dart';

import '../../helpers/app_harness.dart';
import '../../helpers/io_harness.dart';

/// 插件验证：示例插件装进 App 后，和内置模块一样出现在导航、首页、命令面板里。
/// 需要 QuickJS 的 Linux 库：LD_LIBRARY_PATH 指到 flutter_js 的 linux/shared（check.sh 会设）
void main() {
  late PluginStore store;

  setUp(() {
    final tmp = Directory.systemTemp.createTempSync('mosaic_plugins_');
    addTearDown(() => tmp.deleteSync(recursive: true));
    store = PluginStore(Directory('${tmp.path}/plugins'));
  });

  Future<void> writePlugin(String id, String json, String ui, String js) async {
    final dir = Directory('${store.root.path}/$id')
      ..createSync(recursive: true);
    File('${dir.path}/plugin.json').writeAsStringSync(json);
    File('${dir.path}/ui.rfwtxt').writeAsStringSync(ui);
    File('${dir.path}/main.js').writeAsStringSync(js);
  }

  Future<ProviderContainer> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize =
        const Size(1280, 900) * tester.view.devicePixelRatio;
    addTearDown(tester.view.resetPhysicalSize);
    final plugins = await tester.runAsync(store.loadAll);
    final container = ProviderContainer(
      overrides: testAppOverrides(
        modules: <AppModule>[
          const HomeModule(),
          for (final p in plugins!) PluginModule(p),
        ],
      ),
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const MosaicApp()),
    );
    await settleIo(tester, rounds: 20);
    return container;
  }

  testWidgets('计数器：首页小组件、页面、命令、存储都能用', (tester) async {
    await tester.runAsync(() => store.installSample('counter'));
    final c = await pumpApp(tester);

    // 首页小组件（插件在模块初始化时才加载）
    expect(find.text('点了这么多下'), findsOneWidget);
    expect(find.text('0'), findsOneWidget);
    await tester.tap(find.text('加一'));
    await tester.pumpAndSettle();
    expect(find.text('1'), findsOneWidget);

    // 侧栏里有「计数器」，页面也是插件画的
    c.read(routerProvider).go('/counter');
    await settleIo(tester);
    expect(find.text('已经点了 1 下'), findsOneWidget);
    await tester.tap(find.text('加十'));
    await tester.pumpAndSettle();
    expect(find.text('已经点了 11 下'), findsOneWidget);

    // 命令面板里的「计数器清零」
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(CommandPalette),
        matching: find.byType(EditableText),
      ),
      '计数器清零',
    );
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settleIo(tester);
    expect(find.text('还没开始'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('权限：没声明 network 不能联网，没声明 storage 不能存；错误显示在插件下面', (tester) async {
    await tester.runAsync(
      () => writePlugin(
        'sneaky',
        '{"id":"sneaky","name":"偷偷联网","permissions":[],'
            '"homeWidget":{"title":"偷偷联网"}}',
        'import core; import mosaic;\n'
            'widget HomeWidget = Label(text: data.msg);',
        'mosaic.setState({msg: "开始"});\n'
            'mosaic.fetch("https://example.com").then(\n'
            '  (t) => mosaic.setState({msg: "居然成功了"}),\n'
            '  (e) => mosaic.setState({msg: "被拦住：" + e.message}));\n'
            'mosaic.storage.set("a", 1);',
      ),
    );
    await pumpApp(tester);
    expect(find.textContaining('被拦住：没有 network 权限'), findsOneWidget);
    expect(find.textContaining('没有 storage 权限'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('脚本写错了：错误显示出来，App 不崩', (tester) async {
    await tester.runAsync(
      () => writePlugin(
        'broken',
        '{"id":"broken","name":"写错了","homeWidget":{"title":"写错了"}}',
        'import core; import mosaic;\n'
            'widget HomeWidget = Button(label: "点我", onPressed: event "go" {});',
        'mosaic.on("go", () => { notDefined(); });',
      ),
    );
    await pumpApp(tester);
    await tester.tap(find.text('点我'));
    await tester.pumpAndSettle();
    expect(find.textContaining('notDefined'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
}
