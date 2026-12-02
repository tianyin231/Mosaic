import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/app/plugins/installed_plugins.dart';
import 'package:mosaic/app/plugins/plugin_folders.dart';
import 'package:mosaic/app/plugins/plugin_package.dart';
import 'package:mosaic/app/plugins/plugin_store.dart';
import 'package:mosaic/app/plugins/plugin_toast.dart';
import 'package:mosaic/core/module/plugin_logs.dart';
import 'package:mosaic/core/module/plugin_manager.dart';
import 'package:mosaic/core/services/settings/key_value_store.dart';
import 'package:mosaic/modules/home/home_module.dart';

import '../../helpers/app_harness.dart';
import '../../helpers/fake_module.dart';
import '../../helpers/plugin_zips.dart';
import '../../helpers/plugins.dart';

/// 开发模式（P4-5b）：连接文件夹、改了自动重新装上、新建插件
void main() {
  // 新建插件从打包的模板读（rootBundle）
  TestWidgetsFlutterBinding.ensureInitialized();

  late MemoryKeyValueStore store;
  late Map<String, StreamController<FileSystemEvent>> events;
  late List<String> toasts;
  late Directory src;

  setUp(() {
    store = MemoryKeyValueStore();
    events = {};
    toasts = [];
    src = Directory.systemTemp.createTempSync('mosaic_dev_');
    addTearDown(() => src.deleteSync(recursive: true));
  });

  ProviderContainer container({
    bool fakeEvents = true,
    PluginStore? pluginStore,
    PluginLoad plugins = const PluginLoad(),
    List<Override> overrides = const [],
  }) {
    final c = ProviderContainer(
      overrides: [
        ...testAppOverrides(
          modules: [const HomeModule(), FakeModule('music')],
          store: store,
          pluginStore: pluginStore,
          plugins: plugins,
        ),
        if (fakeEvents)
          pluginFolderEventsProvider.overrideWithValue(
            (path) => (events[path] ??= StreamController.broadcast()).stream,
          ),
        pluginFolderDebounceProvider.overrideWithValue(Duration.zero),
        pluginToastProvider.overrideWithValue(toasts.add),
        ...overrides,
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  void write({
    String id = 'notes',
    String version = '0.1.0',
    List<String> permissions = const ['storage'],
    int api = 1,
    String js = '// 一',
    String? manifest,
  }) {
    File('${src.path}/plugin.json').writeAsStringSync(
      manifest ??
          minimalManifest(
            id: id,
            version: version,
            permissions: permissions,
            api: api,
          ),
    );
    File('${src.path}/main.js').writeAsStringSync(js);
  }

  Future<void> until(
    FutureOr<bool> Function() done, {
    Duration timeout = const Duration(seconds: 5),
  }) async {
    final sw = Stopwatch()..start();
    while (!await done()) {
      if (sw.elapsed > timeout) fail('等了 ${timeout.inSeconds} 秒也没等到');
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }

  List<String> logs(ProviderContainer c) => [
    for (final e in c.read(pluginLogBookProvider).entries('notes'))
      '[${e.level.name}] ${e.message}',
  ];

  Future<String?> installedJs(ProviderContainer c) => c
      .read(installedPluginsProvider)
      .singleWhere((m) => m.id == 'notes')
      .plugin
      .read(PluginPackage.scriptFile);

  /// 从 [src] 装上 notes 并连接，等第一次对完
  Future<(ProviderContainer, PluginFolderWatcher)> connected() async {
    write();
    final c = container();
    final manager = c.read(pluginManagerProvider);
    await manager.install(await manager.inspect(PluginFolder(src.path)));
    await manager.connect('notes', src.path);
    final watcher = c.read(pluginFolderWatcherProvider);
    await watcher.idle;
    c.read(pluginLogBookProvider).clear('notes');
    return (c, watcher);
  }

  /// 文件夹里来一个变化，等它排上
  Future<void> touchOnly() async {
    events[src.path]!.add(
      FileSystemModifyEvent('${src.path}/main.js', false, true),
    );
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
  }

  /// 文件夹里来一个变化，等对完
  Future<void> touch(PluginFolderWatcher watcher) async {
    await touchOnly();
    await watcher.idle;
  }

  group('连接的文件夹', () {
    test('记在设置里，重新打开 App 还在；断开就没了', () async {
      final c = container();
      await c.read(pluginFoldersController.notifier).connect('a', '/x/a');
      await c.read(pluginFoldersController.notifier).connect('b', '/x/b');
      expect(c.read(pluginFoldersProvider), {'a': '/x/a', 'b': '/x/b'});
      expect(jsonDecode(store.get('shell.pluginFolders')! as String), {
        'a': '/x/a',
        'b': '/x/b',
      });

      final again = container();
      expect(again.read(pluginFoldersProvider), {'a': '/x/a', 'b': '/x/b'});
      await again.read(pluginFoldersController.notifier).disconnect('a');
      await again.read(pluginFoldersController.notifier).disconnect('b');
      expect(again.read(pluginFoldersProvider), isEmpty);
      expect(store.get('shell.pluginFolders'), isNull);
    });

    test('存坏了的当作没有', () async {
      await store.set('shell.pluginFolders', '{坏的');
      expect(container().read(pluginFoldersProvider), isEmpty);
      await store.set('shell.pluginFolders', '{"a": 1, "b": "/x/b"}');
      expect(container().read(pluginFoldersProvider), {'b': '/x/b'});
    });

    test('只能连接装好的插件；连接时调试日志里记一条', () async {
      final (c, _) = await connected();
      final manager = c.read(pluginManagerProvider);
      await expectLater(
        manager.connect('other', src.path),
        throwsArgumentError,
      );
      await manager.connect('notes', '${src.path}/别处');
      expect(logs(c).single, contains('连接了文件夹 ${src.path}/别处'));
    });

    test('卸载时断开', () async {
      final (c, watcher) = await connected();
      await c.read(pluginManagerProvider).uninstall('notes', deleteData: false);
      expect(c.read(pluginFoldersProvider), isEmpty);
      expect(watcher.watching, isEmpty);
    });
  });

  group('改了自动重新装上', () {
    test('改了：重新装上，调试日志里有「装上了」，弹一句', () async {
      final (c, watcher) = await connected();
      write(version: '0.2.0', js: '// 二');
      await touch(watcher);
      expect(await installedJs(c), '// 二');
      expect(c.read(installedPluginsProvider).single.manifest.version, '0.2.0');
      expect(logs(c), ['[info] 装上了 0.2.0']);
      expect(toasts, ['重新装上了「插件 notes」']);
    });

    test('没改（编辑器存了一遍）：什么都不做', () async {
      final (c, watcher) = await connected();
      final before = c.read(installedPluginsProvider).single;
      await touch(watcher);
      expect(c.read(installedPluginsProvider).single, same(before));
      expect(logs(c), isEmpty);
      expect(toasts, isEmpty);
    });

    test('写错了：不装，原因写进调试日志', () async {
      final (c, watcher) = await connected();
      write(manifest: '{"api": 1,', js: '// 二');
      await touch(watcher);
      expect(await installedJs(c), '// 一');
      expect(logs(c).single, startsWith('[error] 文件夹里改的没装上：'));
      expect(toasts, ['「插件 notes」改的没装上，原因在调试日志里']);
    });

    test('要了新的权限：不装，要用户重新导入确认', () async {
      final (c, watcher) = await connected();
      write(permissions: ['storage', 'network', 'timer'], api: 2, js: '// 二');
      await touch(watcher);
      expect(await installedJs(c), '// 一');
      expect(logs(c).single, contains('[warning]'));
      expect(logs(c).single, contains('network、timer'));
      expect(logs(c).single, contains('重新导入'));

      // 少要了权限没关系
      write(permissions: [], js: '// 三');
      await touch(watcher);
      expect(await installedJs(c), '// 三');
    });

    test('id 改了：不装', () async {
      final (c, watcher) = await connected();
      write(id: 'other', js: '// 二');
      await touch(watcher);
      expect(await installedJs(c), '// 一');
      expect(c.read(installedPluginsProvider).map((m) => m.id), ['notes']);
      expect(logs(c).single, contains('「other」'));
    });

    test('文件夹不见了：说清楚', () async {
      final (c, watcher) = await connected();
      await c
          .read(pluginFoldersController.notifier)
          .connect('notes', '${src.path}/没有这个');
      await watcher.idle;
      expect(logs(c).single, contains('找不到连接的文件夹 ${src.path}/没有这个'));
    });

    test('对的时候又改了：对完再来一遍', () async {
      write();
      final firstRead = Completer<void>();
      var reads = 0;
      final c = container(
        overrides: [
          pluginFolderReaderProvider.overrideWithValue((dir) async {
            reads++;
            final package = await PluginPackage.fromDirectory(dir, pluginL10n);
            if (reads == 2) await firstRead.future;
            return package;
          }),
        ],
      );
      final manager = c.read(pluginManagerProvider);
      await manager.install(await manager.inspect(PluginFolder(src.path)));
      await manager.connect('notes', src.path);
      final watcher = c.read(pluginFolderWatcherProvider);
      await watcher.idle;
      expect(reads, 1);

      write(js: '// 二');
      events[src.path]!.add(
        FileSystemModifyEvent('${src.path}/main.js', false, true),
      );
      await until(() => reads == 2);
      // 第二次读到了「二」，还没装；这时又改了
      write(js: '// 三');
      await touchOnly();
      firstRead.complete();
      await watcher.idle;
      expect(reads, 3);
      expect(await installedJs(c), '// 三');
    });

    test('盯不住（出错）时也再对一遍', () async {
      final (c, watcher) = await connected();
      write(js: '// 二');
      events[src.path]!.addError(const FileSystemException('没了'));
      await Future<void>.delayed(Duration.zero);
      await watcher.idle;
      expect(await installedJs(c), '// 二');
    });

    test('断开以后不再管', () async {
      final (c, watcher) = await connected();
      await c.read(pluginManagerProvider).disconnect('notes');
      expect(watcher.watching, isEmpty);
      expect(events[src.path]!.hasListener, isFalse);
      write(js: '// 二');
      await watcher.idle;
      expect(await installedJs(c), '// 一');
    });

    test('App 关着时改过：打开以后对一遍', () async {
      write();
      final first = container();
      final pluginStore = first.read(pluginStoreProvider);
      final manager = first.read(pluginManagerProvider);
      await manager.install(await manager.inspect(PluginFolder(src.path)));
      await manager.connect('notes', src.path);

      write(js: '// 关着时改的');
      final c = container(
        pluginStore: pluginStore,
        plugins: await pluginStore.loadAll(pluginL10n),
      );
      await c.read(pluginFolderWatcherProvider).idle;
      expect(await installedJs(c), '// 关着时改的');
    });

    test('真的盯着文件夹（Directory.watch）', () async {
      write();
      final c = container(fakeEvents: false);
      final manager = c.read(pluginManagerProvider);
      await manager.install(await manager.inspect(PluginFolder(src.path)));
      await manager.connect('notes', src.path);
      await c.read(pluginFolderWatcherProvider).idle;
      // 盯上以后才改
      await Future<void>.delayed(const Duration(milliseconds: 100));
      write(js: '// 真的改了');
      // 装的那一下旧文件夹挪走了、新的还没放好，读不到
      await until(() async {
        try {
          return await installedJs(c) == '// 真的改了';
        } on FileSystemException {
          return false;
        }
      });
    });
  });

  group('新建插件', () {
    test('从模板生成：换上 id 和名字，装上并连接', () async {
      final c = container();
      final path = await c
          .read(pluginManagerProvider)
          .create(parent: src.path, id: 'water', name: '喝水提醒');
      expect(path, '${src.path}${Platform.pathSeparator}water');
      for (final name in PluginPackage.fileNames) {
        final text = File('$path/$name').readAsStringSync();
        expect(text, isNot(contains(pluginTemplateId)), reason: name);
        expect(text, isNot(contains(pluginTemplateName)), reason: name);
      }
      final module = c.read(installedPluginsProvider).single;
      expect(module.id, 'water');
      expect(module.manifest.name, '喝水提醒');
      expect(module.manifest.homeWidget!.title, '喝水提醒');
      expect(module.manifest.commands.single.title, startsWith('喝水提醒'));
      expect(
        File('$path/ui.rfwtxt').readAsStringSync(),
        contains('title: "喝水提醒"'),
      );
      expect(c.read(pluginFoldersProvider), {'water': path});
      expect(
        c.read(pluginLogBookProvider).entries('water').last.message,
        contains('连接了文件夹'),
      );
    });

    test('名字里有引号、反斜杠也不会弄坏文件', () async {
      final c = container();
      const name = r'说 "你好" \ 再见';
      await c
          .read(pluginManagerProvider)
          .create(parent: '${src.path}/', id: 'hello', name: name);
      expect(c.read(installedPluginsProvider).single.manifest.name, name);
      expect(Directory('${src.path}/hello').existsSync(), isTrue);
    });

    test('建不了：id 不对、重名、已经装了、文件夹里有东西', () async {
      final c = container();
      final manager = c.read(pluginManagerProvider);
      Matcher error(String text) => throwsA(
        isA<PluginImportException>().having(
          (e) => e.message,
          'message',
          contains(text),
        ),
      );
      await expectLater(
        manager.create(parent: src.path, id: 'Bad', name: 'x'),
        error('Bad'),
      );
      await expectLater(
        manager.create(parent: src.path, id: 'music', name: 'x'),
        error('重名'),
      );
      Directory('${src.path}/taken').createSync();
      File('${src.path}/taken/a.txt').writeAsStringSync('别人的');
      await expectLater(
        manager.create(parent: src.path, id: 'taken', name: 'x'),
        error('已经有东西了'),
      );
      expect(File('${src.path}/taken/a.txt').readAsStringSync(), '别人的');

      // 空文件夹可以用
      Directory('${src.path}/empty').createSync();
      await manager.create(parent: src.path, id: 'empty', name: 'x');
      await expectLater(
        manager.create(parent: '${src.path}/别处', id: 'empty', name: 'x'),
        error('已经装了'),
      );
      expect(c.read(installedPluginsProvider).map((m) => m.id), ['empty']);
    });
  });
}
