import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rfw/rfw.dart';

import 'package:mosaic/app/plugins/plugin_manifest.dart';
import 'package:mosaic/app/plugins/plugin_package.dart';
import 'package:mosaic/app/plugins/plugin_store.dart';
import 'package:mosaic/app/plugins/plugin_ui.dart';
import 'package:mosaic/app/plugins/plugin_widgets.dart';
import 'package:mosaic/design/icons/app_icons.dart';

import '../../helpers/plugins.dart';
import '../../helpers/theme_harness.dart';

void main() {
  group('界面检查', () {
    void rejects(String name, String ui, String message) {
      test(name, () {
        expect(
          () => testPlugin('a', ui: ui),
          throwsA(
            isA<PluginFormatException>().having(
              (e) => e.message,
              'message',
              contains(message),
            ),
          ),
        );
      });
    }

    rejects('语法错误带行号', 'import core;\nwidget Page = Label(', '第 2 行');
    rejects('没有 Page', 'import mosaic; widget A = Label();', '没有「Page」');
    rejects(
      '没有的组件',
      'import core; import mosaic;\n'
          'widget Page = Column(children: [...for a in data.x: Lable()]);',
      '「Page」用了没有的组件「Lable」',
    );
    rejects(
      'switch 里没有的组件',
      'import core; widget Page = switch data.a { true: Foo(), default: Row() };',
      '「Foo」',
    );
    rejects(
      '没有 import 就用',
      'import core; widget Page = Label(text: "x");',
      '「Label」',
    );
    for (final name in ['Image', 'Container', 'Icon']) {
      rejects(
        'core 里没有 $name',
        'import core; widget Page = $name();',
        '没有的组件「$name」',
      );
    }
    rejects('import 别的库', 'import core.widgets; widget Page = Row();', '只能');
    rejects(
      '自己套自己',
      'import core; widget Page = A(); widget A = Center(child: Page());',
      '自己套了自己',
    );

    test('每个新组件都写了从第几版有，而且真的有', () {
      for (final MapEntry(key: name, value: since)
          in pluginWidgetSince.entries) {
        expect(pluginMosaicWidgets().widgets, contains(name));
        expect(since, inInclusiveRange(2, PluginManifest.supportedApi));
      }
    });
    rejects(
      '接口版本 1 用第 3 版的组件 LocalImage',
      'import mosaic; widget Page = LocalImage();',
      '「LocalImage」要用第 3 版接口',
    );
    for (final name in ['ProgressBar', 'ProgressRing', 'Grid']) {
      rejects(
        '接口版本 1 用第 2 版的组件 $name',
        'import core; import mosaic; widget Page = $name();',
        '「$name」要用第 2 版接口',
      );
      test('接口版本 2 可以用 $name；自己定义了同名的也可以', () {
        final ui = 'import core; import mosaic; widget Page = $name();';
        testPlugin('a', manifest: {'api': 2}, ui: ui);
        testPlugin('a', ui: '$ui widget $name = Row();');
      });
    }

    test('可以拆成自己的小组件', () {
      testPlugin(
        'a',
        ui:
            'import core; import mosaic;\n'
            'widget Page = Column(children: [Head(t: "x"), Head(t: "y")]);\n'
            'widget Head = Label(text: args.t);',
      );
    });

    test('没有界面的插件：只有命令也可以；要页面就必须有界面', () {
      const json =
          '{"api":1,"id":"a","name":"a","version":"0.1.0","page":PAGE}';
      PluginPackage.parse({
        'plugin.json': json.replaceFirst('PAGE', 'false'),
      }, pluginL10n);
      expect(
        () => PluginPackage.parse({
          'plugin.json': json.replaceFirst('PAGE', 'true'),
        }, pluginL10n),
        throwsA(isA<PluginFormatException>()),
      );
      expect(
        () => PluginPackage.parse(const {}, pluginL10n),
        throwsA(isA<PluginFormatException>()),
      );
    });
  });

  testWidgets('Icon 用的是我们的：import core 在前面也一样', (tester) async {
    final p = testPlugin(
      'a',
      ui: 'import core; import mosaic; widget Page = Icon(name: "sun");',
    );
    final rt = Runtime()
      ..update(PluginLibraries.core, pluginCoreWidgets())
      ..update(PluginLibraries.mosaic, pluginMosaicWidgets())
      ..update(
        PluginLibraries.plugin,
        parsePluginUi(p.files['ui.rfwtxt']!, p.manifest, pluginL10n),
      );
    addTearDown(rt.dispose);
    await pumpThemed(
      tester,
      RemoteWidget(
        runtime: rt,
        data: DynamicContent(),
        widget: const FullyQualifiedWidgetName(PluginLibraries.plugin, 'Page'),
      ),
    );
    expect(tester.widget<Icon>(find.byType(Icon)).icon, AppIcons.sun);
  });

  group('存放', () {
    late Directory root;
    late PluginStore store;

    setUp(() {
      root = Directory.systemTemp.createTempSync('mosaic_plugins_');
      addTearDown(() => root.deleteSync(recursive: true));
      store = PluginStore(Directory('${root.path}/plugins'));
    });

    Future<List<String>> ids() async => [
      for (final p in (await store.loadAll(pluginL10n)).plugins) p.manifest.id,
    ];

    test('还没有插件', () async => expect(await ids(), isEmpty));

    test('插件文件夹有问题：当作没有插件，不抛异常', () async {
      File(store.root.path).writeAsStringSync('是个文件，不是文件夹');
      expect(await ids(), isEmpty);
      // 上次剩下的还原不了（同名的是个文件）
      File(store.root.path).deleteSync();
      Directory('${store.root.path}/.old-a').createSync(recursive: true);
      File('${store.root.path}/a').writeAsStringSync('');
      expect(await ids(), isEmpty);
    });

    test('装、换、卸', () async {
      await store.install(testPlugin('b', js: 'let a = 1;'));
      await store.install(testPlugin('a'));
      expect(await ids(), ['a', 'b']);

      // 新版本没有 main.js 了，旧的不会留下
      final b = await store.install(
        testPlugin('b', manifest: {'version': '0.2.0'}),
      );
      expect(b.manifest.version, '0.2.0');
      expect(await b.read('main.js'), isNull);
      expect(await b.read('ui.rfwtxt'), contains('Page'));

      await store.uninstall('b');
      await store.uninstall('b');
      expect(await ids(), ['a']);
    });

    test('从文件夹读', () async {
      final dir = Directory('${root.path}/src')..createSync();
      File('${dir.path}/plugin.json')
          .writeAsStringSync('{"api":1,"id":"a","name":"a","version":"0.1.0"}');
      File('${dir.path}/secret.txt').writeAsStringSync('别带上');
      final p = await PluginPackage.fromDirectory(dir, pluginL10n);
      expect(p.files.keys, ['plugin.json']);
    });

    test('读不出来的跳过，不影响别的', () async {
      await store.install(testPlugin('good'));
      Directory('${store.root.path}/bad').createSync();
      File('${store.root.path}/bad/plugin.json').writeAsStringSync('{');
      // 文件夹名和 id 不一样
      await Directory('${store.root.path}/good')
          .rename('${store.root.path}/renamed');
      await store.install(testPlugin('other'));
      expect(await ids(), ['other']);
    });

    test('上次换到一半：旧的还原，没写完的删掉', () async {
      await store.install(testPlugin('a'));
      final dir = store.root.path;
      Directory('$dir/a').renameSync('$dir/.old-a');
      Directory('$dir/.tmp-a').createSync();
      expect(await ids(), ['a']);
      expect(Directory('$dir/.tmp-a').existsSync(), isFalse);
      expect(Directory('$dir/.old-a').existsSync(), isFalse);
    });
  });
}
