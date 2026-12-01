import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/plugins/installed_plugins.dart';
import 'package:mosaic/app/plugins/plugin_package.dart';
import 'package:mosaic/app/router.dart';
import 'package:mosaic/app/shell/side_nav.dart';
import 'package:mosaic/core/module/module_registry.dart';
import 'package:mosaic/core/module/plugin_manager.dart';
import 'package:mosaic/core/services/settings/key_value_store.dart';
import 'package:mosaic/design/components/toast.dart';
import 'package:mosaic/modules/home/home_module.dart';
import 'package:mosaic/modules/settings/data/plugin_picker.dart';
import 'package:mosaic/modules/settings/settings_module.dart';
import 'package:mosaic/modules/settings/ui/pages/plugin_detail_page.dart';
import 'package:mosaic/modules/settings/ui/pages/plugins_page.dart';

import '../../helpers/fake_module.dart';
import '../../helpers/io_harness.dart';
import '../../helpers/plugin_zips.dart';
import 'settings_harness.dart';

/// 插件的导入、更新、卸载（P4-3）
void main() {
  late MemoryKeyValueStore store;

  /// 下一次选到的压缩包；null 是取消
  PickedPluginZip? picked;
  String? pickedFolder;
  var reads = 0;

  setUp(() {
    store = MemoryKeyValueStore();
    picked = null;
    pickedFolder = null;
    reads = 0;
  });

  void choose(Uint8List zip, {int? length}) => picked = PickedPluginZip(
    length: length ?? zip.length,
    read: () async {
      reads++;
      return zip;
    },
  );

  Uint8List zip({
    String id = 'notes',
    String version = '0.1.0',
    List<String> permissions = const [],
    Map<String, Object> files = const {},
    String extra = '',
  }) => zipOf({
    'plugin.json': minimalManifest(
      id: id,
      version: version,
      permissions: permissions,
    ).replaceFirst('"name"', '$extra"name"'),
    ...files,
  });

  Future<ProviderContainer> pump(
    WidgetTester tester, {
    Size size = const Size(1280, 1400),
    bool folders = true,
  }) async {
    final c = await pumpSettings(
      tester,
      store: store,
      size: size,
      modules: [
        const HomeModule(),
        FakeModule('music'),
        const SettingsModule(),
      ],
      overrides: [
        pickPluginZipProvider.overrideWithValue((_) async => picked),
        pickPluginFolderProvider.overrideWithValue((_) async => pickedFolder),
        canImportFolderProvider.overrideWithValue(folders),
      ],
    );
    await tester.ensureVisible(find.text('管理插件'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('管理插件'));
    await tester.pumpAndSettle();
    // 轻提示是全局的，别留到下一个测试
    addTearDown(AppToast.dismiss);
    return c;
  }

  Future<void> tapImport(WidgetTester tester) async {
    await tester.tap(find.text('导入压缩包…'));
    await tester.pumpAndSettle();
  }

  /// 确认弹窗里的按钮（和页面上的字区分开）
  Future<void> tapLast(WidgetTester tester, String label) async {
    await tester.tap(find.text(label).last);
    await settleManyIo(tester);
  }

  Future<void> install(WidgetTester tester, Uint8List z) async {
    choose(z);
    await tapImport(tester);
    await tapLast(tester, '安装');
    AppToast.dismiss();
    await tester.pumpAndSettle();
  }

  List<String> ids(ProviderContainer c) => [
    for (final m in c.read(installedPluginsProvider)) m.id,
  ];

  group('导入', () {
    testWidgets('先看权限，点安装才装；说明在哪里能看到', (tester) async {
      final c = await pump(tester);
      choose(
        zip(
          permissions: ['network', 'storage'],
          extra: '"author":"小明","description":"随手记","page":true,',
          files: {
            'ui.rfwtxt':
                'import core; import mosaic; widget Page = Label(text: "x");',
          },
        ),
      );
      await tapImport(tester);
      expect(find.text('安装「插件 notes」？'), findsOneWidget);
      expect(find.text('随手记'), findsOneWidget);
      expect(find.text('版本 0.1.0'), findsOneWidget);
      expect(find.text('作者 小明'), findsOneWidget);
      expect(find.text('存储'), findsOneWidget);
      expect(find.text('联网'), findsOneWidget);
      expect(find.textContaining('新要的'), findsNothing);
      expect(ids(c), isEmpty);

      await tapLast(tester, '安装');
      expect(ids(c), ['notes']);
      expect(find.text('装好了「插件 notes」，在这里：导航'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(Sidebar),
          matching: find.text('插件 notes'),
        ),
        findsOneWidget,
      );
      expect(find.byType(PluginsPage), findsOneWidget);
    });

    testWidgets('看了以后取消：什么都没装', (tester) async {
      final c = await pump(tester);
      choose(zip());
      await tapImport(tester);
      await tapLast(tester, '取消');
      expect(ids(c), isEmpty);
      expect(c.read(pluginStoreProvider).root.existsSync(), isFalse);
    });

    testWidgets('没选文件：什么都不发生', (tester) async {
      final c = await pump(tester);
      await tapImport(tester);
      expect(find.text('不能导入'), findsNothing);
      expect(ids(c), isEmpty);
    });

    testWidgets('没有权限的也说清楚', (tester) async {
      await pump(tester);
      choose(zip());
      await tapImport(tester);
      expect(find.text('没有申请权限'), findsOneWidget);
    });

    testWidgets('写错了：说清楚哪里不对', (tester) async {
      final c = await pump(tester);
      choose(zip(id: 'music'));
      await tapImport(tester);
      expect(find.text('不能导入'), findsOneWidget);
      expect(find.textContaining('重名'), findsOneWidget);
      await tapLast(tester, '关闭');
      expect(find.text('不能导入'), findsNothing);
      expect(ids(c), isEmpty);
    });

    testWidgets('太大的压缩包不读进内存', (tester) async {
      await pump(tester);
      choose(Uint8List(8), length: PluginZip.maxBytes + 1);
      await tapImport(tester);
      expect(find.textContaining('太大了'), findsOneWidget);
      expect(reads, 0);
    });

    testWidgets('选文件时出了意外：有提示，不崩', (tester) async {
      await pump(tester);
      picked = PickedPluginZip(
        length: 1,
        read: () async => throw const FileSystemException('读不了'),
      );
      await tapImport(tester);
      expect(find.text('不能导入'), findsOneWidget);
    });

    testWidgets('从文件夹导入（便签例子）', (tester) async {
      final c = await pump(tester);
      pickedFolder = 'docs/plugins/examples/notes';
      await tester.tap(find.text('导入文件夹…'));
      await settleManyIo(tester);
      expect(find.text('安装「便签」？'), findsOneWidget);
      await tapLast(tester, '安装');
      expect(ids(c), ['notes']);
    });

    testWidgets('手机上只有压缩包', (tester) async {
      await pump(tester, size: const Size(390, 844), folders: false);
      expect(find.text('导入压缩包…'), findsOneWidget);
      expect(find.text('导入文件夹…'), findsNothing);
    });

    testWidgets('小屏手机、说明很长：按钮看得见', (tester) async {
      final c = await pump(tester, size: const Size(360, 560), folders: false);
      choose(
        zip(
          permissions: ['network', 'storage'],
          extra: '"author":"小明","description":"${'很长的说明，' * 12}",',
        ),
      );
      await tapImport(tester);
      expect(tester.takeException(), isNull);
      final button = tester.getRect(find.text('安装').last);
      expect(button.bottom, lessThan(560));
      await tapLast(tester, '安装');
      expect(ids(c), ['notes']);
    });
  });

  group('更新', () {
    testWidgets('标出新要的权限；装好是新版本', (tester) async {
      final c = await pump(tester);
      await install(tester, zip(permissions: ['storage']));
      choose(zip(version: '0.2.0', permissions: ['storage', 'network']));
      await tapImport(tester);
      expect(find.text('更新「插件 notes」？'), findsOneWidget);
      expect(find.text('版本 0.1.0 → 0.2.0'), findsOneWidget);
      expect(find.text('联网（新要的）'), findsOneWidget);
      expect(find.text('存储'), findsOneWidget);
      await tapLast(tester, '更新');
      expect(
        c.read(moduleRegistryProvider).byId('notes')!.pluginInfo.version,
        '0.2.0',
      );
      expect(find.text('「插件 notes」换成了 0.2.0'), findsOneWidget);
    });

    testWidgets('换成旧版本：提醒', (tester) async {
      await pump(tester);
      await install(tester, zip(version: '0.2.0'));
      choose(zip());
      await tapImport(tester);
      expect(find.text('把「插件 notes」换成旧版本？'), findsOneWidget);
      expect(find.textContaining('它可能读不了'), findsOneWidget);
    });

    testWidgets('一样的版本：重新安装', (tester) async {
      await pump(tester);
      await install(tester, zip());
      choose(zip());
      await tapImport(tester);
      expect(find.text('重新安装「插件 notes」？'), findsOneWidget);
    });
  });

  group('卸载', () {
    Future<ProviderContainer> openDetail(WidgetTester tester) async {
      final c = await pump(tester);
      await install(tester, zip(permissions: ['storage']));
      await store.set('notes.data.a', '1');
      await store.set('music.volume', 0.5);
      await tester.tap(
        find.descendant(
          of: find.byType(PluginsPage),
          matching: find.text('插件 notes'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(PluginDetailPage), findsOneWidget);
      await tester.tap(find.text('卸载'));
      await tester.pumpAndSettle();
      expect(find.text('卸载「插件 notes」？'), findsOneWidget);
      return c;
    }

    testWidgets('保留数据：回到列表，不会又被推回详情页', (tester) async {
      final c = await openDetail(tester);
      await tapLast(tester, '卸载，保留数据');
      expect(ids(c), isEmpty);
      expect(store.get('notes.data.a'), '1');
      expect(find.byType(PluginDetailPage), findsNothing);
      expect(find.byType(PluginsPage), findsOneWidget);
      expect(find.text('卸载了「插件 notes」'), findsOneWidget);
    });

    testWidgets('连数据一起删：只删它的', (tester) async {
      final c = await openDetail(tester);
      await tapLast(tester, '连数据一起删');
      expect(ids(c), isEmpty);
      expect(store.get('notes.data.a'), isNull);
      expect(store.get('music.volume'), 0.5);
    });

    testWidgets('取消：还在', (tester) async {
      final c = await openDetail(tester);
      await tapLast(tester, '取消');
      expect(ids(c), ['notes']);
      expect(find.byType(PluginDetailPage), findsOneWidget);
    });

    testWidgets('直接打开详情地址的（没有上一页）也能回列表', (tester) async {
      final c = await pump(tester);
      await install(tester, zip());
      c.read(routerProvider).go('/settings/plugins/notes');
      await tester.pumpAndSettle();
      await tester.tap(find.text('卸载'));
      await tester.pumpAndSettle();
      await tapLast(tester, '卸载，保留数据');
      expect(ids(c), isEmpty);
      expect(find.byType(PluginDetailPage), findsNothing);
      expect(find.byType(PluginsPage), findsOneWidget);
    });

    testWidgets('原生插件没有卸载', (tester) async {
      await pump(tester);
      await tester.tap(find.text('假模块 music').last);
      await tester.pumpAndSettle();
      expect(find.byType(PluginDetailPage), findsOneWidget);
      expect(find.text('卸载'), findsNothing);
      expect(find.text('隐藏'), findsOneWidget);
    });
  });

  testWidgets('读不出来的：说明原因，问一句再删', (tester) async {
    final c = await pump(tester);
    expect(find.text('读不出来的'), findsNothing);
    final root = c.read(pluginStoreProvider).root;
    Directory('${root.path}old').createSync(recursive: true);
    File('${root.path}old/${PluginPackage.manifestFile}')
        .writeAsStringSync('{}');
    c.read(brokenPluginsController.notifier).state = const [
      BrokenPlugin(folder: 'old', reason: '缺少「api」'),
    ];
    await tester.pumpAndSettle();
    expect(find.text('读不出来的'), findsOneWidget);
    expect(find.text('缺少「api」'), findsOneWidget);
    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();
    await tapLast(tester, '取消');
    expect(Directory('${root.path}old').existsSync(), isTrue);
    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();
    await tapLast(tester, '删除');
    expect(Directory('${root.path}old').existsSync(), isFalse);
    expect(find.text('读不出来的'), findsNothing);
  });
}
