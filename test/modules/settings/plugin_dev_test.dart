import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/app/plugins/installed_plugins.dart';
import 'package:mosaic/app/plugins/plugin_folders.dart';
import 'package:mosaic/core/module/plugin_manager.dart';
import 'package:mosaic/design/components/text_field.dart';
import 'package:mosaic/design/components/toast.dart';
import 'package:mosaic/modules/home/home_module.dart';
import 'package:mosaic/modules/settings/data/plugin_picker.dart';
import 'package:mosaic/modules/settings/settings_module.dart';
import 'package:mosaic/modules/settings/ui/pages/plugin_detail_page.dart';
import 'package:mosaic/modules/settings/ui/pages/plugins_page.dart';
import 'package:mosaic/modules/settings/ui/widgets/create_plugin_sheet.dart';

import '../../helpers/fake_module.dart';
import '../../helpers/io_harness.dart';
import '../../helpers/plugin_zips.dart';
import 'settings_harness.dart';

/// 开发模式的界面（P4-5b）：新建插件、连接文件夹
void main() {
  late Directory tmp;
  String? pickedFolder;
  String? copied;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('mosaic_dev_ui_');
    addTearDown(() => tmp.deleteSync(recursive: true));
    pickedFolder = null;
    copied = null;
  });

  Future<ProviderContainer> pump(
    WidgetTester tester, {
    bool desktop = true,
  }) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map<Object?, Object?>)['text'] as String?;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    final c = await pumpSettings(
      tester,
      size: desktop ? const Size(1280, 1400) : const Size(390, 1400),
      modules: [
        const HomeModule(),
        FakeModule('music'),
        const SettingsModule(),
      ],
      overrides: [
        pickPluginFolderProvider.overrideWithValue((_) async => pickedFolder),
        pickPluginZipProvider.overrideWithValue((_) async {
          final zip = zipOf({'plugin.json': minimalManifest()});
          return PickedPluginZip(length: zip.length, read: () async => zip);
        }),
        canImportFolderProvider.overrideWithValue(desktop),
        // 不真的盯着文件夹：自动刷新在 plugin_folders_test 里测
        pluginFolderEventsProvider.overrideWithValue(
          (_) => const Stream.empty(),
        ),
        pluginFolderDebounceProvider.overrideWithValue(Duration.zero),
      ],
    );
    await tester.ensureVisible(find.text('管理插件'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('管理插件'));
    await tester.pumpAndSettle();
    addTearDown(AppToast.dismiss);
    return c;
  }

  List<String> ids(ProviderContainer c) => [
    for (final m in c.read(installedPluginsProvider)) m.id,
  ];

  Future<void> tapLast(WidgetTester tester, String label) async {
    await tester.tap(find.text(label).last);
    await settleManyIo(tester);
  }

  /// 一个插件的源文件夹
  String source(String id, {String js = '// 一'}) {
    final dir = Directory('${tmp.path}/$id')..createSync(recursive: true);
    File('${dir.path}/plugin.json').writeAsStringSync(minimalManifest(id: id));
    File('${dir.path}/main.js').writeAsStringSync(js);
    return dir.path;
  }

  group('新建插件', () {
    Future<void> openSheet(WidgetTester tester) async {
      await tester.tap(find.text('新建插件…'));
      await tester.pumpAndSettle();
      expect(find.text('新建插件'), findsOneWidget);
    }

    Future<void> fill(WidgetTester tester, String name, String id) async {
      final fields = find.descendant(
        of: find.byType(CreatePluginSheet),
        matching: find.byType(AppTextField),
      );
      await tester.enterText(fields.first, name);
      // 像用户那样点一下第二个框（直接 enterText 在测试里切不过去焦点）
      await tester.tap(fields.last);
      await tester.pump();
      await tester.enterText(fields.last, id);
      await tester.pumpAndSettle();
    }

    testWidgets('填名字和 id、选位置：生成、装上、连接，告诉用户文件在哪', (tester) async {
      final c = await pump(tester);
      await openSheet(tester);
      pickedFolder = tmp.path;
      await fill(tester, '  喝水提醒 ', 'water');
      await tapLast(tester, '选位置…');
      final path = '${tmp.path}${Platform.pathSeparator}water';
      expect(find.text('建好了「喝水提醒」'), findsOneWidget);
      expect(find.textContaining(path), findsOneWidget);
      expect(ids(c), ['water']);
      expect(c.read(pluginFoldersProvider), {'water': path});
      expect(File('$path/main.js').existsSync(), isTrue);

      await tapLast(tester, '复制路径');
      expect(copied, path);
      expect(find.text('路径已复制'), findsOneWidget);
      expect(find.text('建好了「喝水提醒」'), findsNothing);
    });

    testWidgets('名字没写、id 不对、id 重名：说清楚，不往下走', (tester) async {
      final c = await pump(tester);
      await openSheet(tester);
      await tapLast(tester, '选位置…');
      expect(find.text('写个名字'), findsOneWidget);
      expect(find.text('只能用小写字母和数字，字母开头'), findsOneWidget);

      await fill(tester, '音乐', 'music');
      await tapLast(tester, '选位置…');
      expect(find.text('写个名字'), findsNothing);
      expect(find.text('已经有 id 是「music」的插件了'), findsOneWidget);

      await fill(tester, '音乐', 'Water');
      await tapLast(tester, '选位置…');
      expect(find.text('只能用小写字母和数字，字母开头'), findsOneWidget);
      expect(find.text('新建插件'), findsOneWidget);
      expect(ids(c), isEmpty);

      await tapLast(tester, '取消');
      expect(find.text('新建插件'), findsNothing);
    });

    testWidgets('没选位置：什么都不建', (tester) async {
      final c = await pump(tester);
      await openSheet(tester);
      await fill(tester, '喝水提醒', 'water');
      await tapLast(tester, '选位置…');
      expect(find.text('新建插件'), findsNothing);
      expect(ids(c), isEmpty);
    });

    testWidgets('位置上已经有同名的文件夹、里面有东西：建不了', (tester) async {
      final c = await pump(tester);
      source('water');
      await openSheet(tester);
      pickedFolder = tmp.path;
      await fill(tester, '喝水提醒', 'water');
      await tester.tap(find.text('选位置…'));
      await settleManyIo(tester);
      expect(find.text('建不了'), findsOneWidget);
      expect(find.textContaining('已经有东西了'), findsOneWidget);
      expect(ids(c), isEmpty);
    });
  });

  group('连接文件夹', () {
    Future<ProviderContainer> openDetail(WidgetTester tester) async {
      final c = await pump(tester);
      pickedFolder = source('notes');
      await tester.tap(find.text('导入文件夹…'));
      await settleManyIo(tester);
      await tapLast(tester, '安装');
      AppToast.dismiss();
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(PluginsPage),
          matching: find.text('插件 notes'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(PluginDetailPage), findsOneWidget);
      await tester.ensureVisible(find.text('连接文件夹'));
      await tester.pumpAndSettle();
      return c;
    }

    testWidgets('选文件夹：看过再装，连上以后显示路径；可以断开', (tester) async {
      final c = await openDetail(tester);
      final path = source('notes', js: '// 二');
      pickedFolder = path;
      await tapLast(tester, '选文件夹…');
      expect(find.text('重新安装「插件 notes」？'), findsOneWidget);
      await tapLast(tester, '重新安装');
      expect(c.read(pluginFoldersProvider), {'notes': path});
      expect(find.text('「插件 notes」连接好了：文件一保存就自动重新装上'), findsOneWidget);
      AppToast.dismiss();
      await tester.pumpAndSettle();
      expect(find.text('已连接文件夹'), findsOneWidget);
      expect(find.textContaining(path), findsOneWidget);
      expect(find.text('连接文件夹'), findsNothing);

      await tapLast(tester, '断开');
      expect(c.read(pluginFoldersProvider), isEmpty);
      expect(find.text('连接文件夹'), findsOneWidget);
      expect(ids(c), ['notes']);
    });

    testWidgets('选的是别的插件：不装、不连', (tester) async {
      final c = await openDetail(tester);
      pickedFolder = source('other');
      await tapLast(tester, '选文件夹…');
      expect(find.text('不能导入'), findsOneWidget);
      expect(find.text('这个文件夹里是「插件 other」（id：other），不是这个插件'), findsOneWidget);
      await tapLast(tester, '关闭');
      expect(ids(c), ['notes']);
      expect(c.read(pluginFoldersProvider), isEmpty);
    });

    testWidgets('看了以后取消：不连', (tester) async {
      final c = await openDetail(tester);
      pickedFolder = source('notes');
      await tapLast(tester, '选文件夹…');
      await tapLast(tester, '取消');
      expect(c.read(pluginFoldersProvider), isEmpty);
    });

    testWidgets('重新导入：从连接的文件夹，看过权限再装', (tester) async {
      final c = await openDetail(tester);
      final path = source('notes');
      await c.read(pluginManagerProvider).connect('notes', path);
      await settleManyIo(tester);
      File('$path/plugin.json').writeAsStringSync(
        minimalManifest(version: '0.2.0', permissions: ['network']),
      );
      await tester.ensureVisible(find.text('重新导入'));
      await tapLast(tester, '重新导入');
      expect(find.text('更新「插件 notes」？'), findsOneWidget);
      expect(find.text('联网（新要的）'), findsOneWidget);
      await tapLast(tester, '更新');
      expect(c.read(installedPluginsProvider).single.manifest.version, '0.2.0');
      expect(c.read(pluginFoldersProvider), {'notes': path});
    });
  });

  testWidgets('手机上没有开发模式', (tester) async {
    final c = await pump(tester, desktop: false);
    expect(find.text('新建插件…'), findsNothing);
    await tester.tap(find.text('导入压缩包…'));
    await settleManyIo(tester);
    await tapLast(tester, '安装');
    expect(ids(c), ['notes']);
    AppToast.dismiss();
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(PluginsPage),
        matching: find.text('插件 notes'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('调试日志'), findsOneWidget);
    expect(find.text('连接文件夹'), findsNothing);
  });
}
