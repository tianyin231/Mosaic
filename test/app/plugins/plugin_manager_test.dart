import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/app/plugins/installed_plugins.dart';
import 'package:mosaic/app/plugins/plugin_store.dart';
import 'package:mosaic/core/module/module_layout.dart';
import 'package:mosaic/core/module/plugin_info.dart';
import 'package:mosaic/core/module/plugin_manager.dart';
import 'package:mosaic/core/services/app_paths.dart';
import 'package:mosaic/core/services/settings/key_value_store.dart';
import 'package:mosaic/modules/home/home_module.dart';

import '../../helpers/app_harness.dart';
import '../../helpers/fake_module.dart';
import '../../helpers/plugin_zips.dart';
import '../../helpers/plugins.dart';

/// 插件管理接口（P4-3）：先看再装、更新、卸载、读不出来的
void main() {
  late MemoryKeyValueStore settings;

  ProviderContainer container({PluginLoad plugins = const PluginLoad()}) {
    settings = MemoryKeyValueStore();
    final c = ProviderContainer(
      overrides: testAppOverrides(
        modules: [const HomeModule(), FakeModule('music')],
        store: settings,
        plugins: plugins,
      ),
    );
    addTearDown(c.dispose);
    return c;
  }

  PluginSource zip(
    String id, {
    String version = '0.1.0',
    List<String> permissions = const [],
  }) => PluginZip(
    zipOf({
      'plugin.json': minimalManifest(
        id: id,
        version: version,
        permissions: permissions,
      ),
    }),
  );

  Matcher importError(String message) => throwsA(
    isA<PluginImportException>().having(
      (e) => e.message,
      'message',
      contains(message),
    ),
  );

  group('先看再装', () {
    test('看的时候什么都没装', () async {
      final c = container();
      final manager = c.read(pluginManagerProvider);
      final candidate = await manager.inspect(
        zip('notes', permissions: ['storage']),
      );
      expect(candidate.id, 'notes');
      expect(candidate.name, '插件 notes');
      expect(candidate.change, PluginChange.install);
      expect(candidate.newPermissions, {PluginPermission.storage});
      expect(c.read(installedPluginsProvider), isEmpty);
      expect(c.read(appPathsProvider).pluginsDir.existsSync(), isFalse);

      await manager.install(candidate);
      expect(c.read(installedPluginsProvider).single.id, 'notes');
      expect(c.read(moduleLayoutProvider).isEnabled('notes'), isTrue);
    });

    test('更新、重装、换旧版；只说新要的权限', () async {
      final c = container();
      final manager = c.read(pluginManagerProvider);
      await manager.install(
        await manager.inspect(
          zip('notes', version: '1.2.0', permissions: ['storage']),
        ),
      );
      for (final (version, change) in [
        ('1.10.0', PluginChange.update),
        ('1.2.0', PluginChange.reinstall),
        ('1.1.9', PluginChange.downgrade),
      ]) {
        final next = await manager.inspect(
          zip('notes', version: version, permissions: ['storage', 'network']),
        );
        expect(next.change, change, reason: version);
        expect(next.installed!.version, '1.2.0');
        expect(next.newPermissions, {PluginPermission.network});
      }
    });

    test('从文件夹', () async {
      final c = container();
      final dir = Directory.systemTemp.createTempSync('mosaic_src_');
      addTearDown(() => dir.deleteSync(recursive: true));
      File('${dir.path}/plugin.json').writeAsStringSync(minimalManifest());
      final candidate = await c
          .read(pluginManagerProvider)
          .inspect(PluginFolder(dir.path));
      expect(candidate.id, 'notes');
    });

    test('和原生插件重名、写错了：不能装', () async {
      final manager = container().read(pluginManagerProvider);
      await expectLater(manager.inspect(zip('music')), importError('重名'));
      await expectLater(manager.inspect(zip('Bad-Id')), importError('Bad-Id'));
      await expectLater(
        manager.inspect(const PluginFolder('/不存在的')),
        importError('plugin.json'),
      );
    });
  });

  group('卸载', () {
    Future<(ProviderContainer, PluginManager)> installed() async {
      final c = container();
      final manager = c.read(pluginManagerProvider);
      await manager.install(await manager.inspect(zip('notes')));
      await settings.set('notes.data.list', '[1]');
      await settings.set('notesx.data.list', '别的插件的');
      await settings.set('music.volume', 0.5);
      c.read(appPathsProvider).moduleDir('notes').createSync(recursive: true);
      c.read(appPathsProvider).moduleDir('music').createSync(recursive: true);
      return (c, manager);
    }

    test('默认留着数据，重新装上还在', () async {
      final (c, manager) = await installed();
      await manager.uninstall('notes', deleteData: false);
      expect(c.read(installedPluginsProvider), isEmpty);
      expect(
        Directory('${c.read(appPathsProvider).pluginsDir.path}notes')
            .existsSync(),
        isFalse,
      );
      expect(settings.get('notes.data.list'), '[1]');
    });

    test('连数据一起删：只删它自己的', () async {
      final (c, manager) = await installed();
      await manager.uninstall('notes', deleteData: true);
      final paths = c.read(appPathsProvider);
      expect(settings.keys.where((k) => k.startsWith('notes.')), isEmpty);
      expect(paths.moduleDir('notes').existsSync(), isFalse);
      // 名字像的、原生插件的都不能动
      expect(settings.get('notesx.data.list'), '别的插件的');
      expect(settings.get('music.volume'), 0.5);
      expect(paths.moduleDir('music').existsSync(), isTrue);
    });

    test('原生插件不能从这里卸，数据碰不到', () async {
      final (c, manager) = await installed();
      await expectLater(
        manager.uninstall('music', deleteData: true),
        throwsArgumentError,
      );
      await expectLater(
        manager.uninstall('nothere', deleteData: true),
        throwsArgumentError,
      );
      expect(settings.get('music.volume'), 0.5);
      expect(c.read(appPathsProvider).moduleDir('music').existsSync(), isTrue);
      // 失败以后还能用
      await manager.uninstall('notes', deleteData: false);
      expect(c.read(installedPluginsProvider), isEmpty);
    });
  });

  group('读不出来的', () {
    /// 在插件目录里放一个坏的、一个和原生插件重名的，重新读
    Future<(ProviderContainer, PluginManager)> withBroken() async {
      final probe = container();
      final root = probe.read(appPathsProvider).pluginsDir;
      final store = PluginStore(root);
      await store.install(testPlugin('music'));
      Directory('${root.path}old').createSync(recursive: true);
      File('${root.path}old/plugin.json')
          .writeAsStringSync('{"id":"old","name":"旧的"}');
      Directory('${root.path}folder').createSync();
      File('${root.path}folder/plugin.json')
          .writeAsStringSync(minimalManifest(id: 'other'));
      final load = await store.loadAll(pluginL10n);
      expect(load.broken.map((b) => b.folder), ['folder', 'old']);

      final c = ProviderContainer(
        overrides: testAppOverrides(
          modules: [const HomeModule(), FakeModule('music')],
          store: settings,
          plugins: load,
          pluginStore: store,
        ),
      );
      addTearDown(c.dispose);
      return (c, c.read(pluginManagerProvider));
    }

    test('列出来，说清楚为什么', () async {
      final (c, _) = await withBroken();
      final broken = {
        for (final b in c.read(brokenPluginsProvider)) b.folder: b.reason,
      };
      expect(broken.keys.toSet(), {'folder', 'old', 'music'});
      expect(broken['old'], contains('api'));
      expect(broken['folder'], contains('other'));
      expect(broken['music'], contains('重名'));
    });

    test('重新装上就不在了；可以删掉', () async {
      final (c, manager) = await withBroken();
      await manager.install(await manager.inspect(zip('old')));
      expect(c.read(brokenPluginsProvider).map((b) => b.folder).toSet(), {
        'folder',
        'music',
      });
      await manager.removeBroken('folder');
      expect(c.read(brokenPluginsProvider).map((b) => b.folder), ['music']);
    });

    test('只能删列出来的，名字里不能有路径', () async {
      final (_, manager) = await withBroken();
      for (final bad in ['notes', '..', '../modules', r'..\modules', '']) {
        await expectLater(manager.removeBroken(bad), throwsArgumentError);
      }
      final store = PluginStore(Directory.systemTemp);
      for (final bad in ['', '.', '..', 'a/b', r'a\b', 'C:']) {
        await expectLater(store.uninstall(bad), throwsArgumentError);
      }
    });
  });

  test('比较版本号：按数字，不按文字', () {
    for (final (a, b, sign) in [
      ('1.10.0', '1.9.0', 1),
      ('1.0.0', '1.0.0', 0),
      ('0.9.9', '1.0.0', -1),
      ('2.0.0', '1.99.99', 1),
    ]) {
      expect(comparePluginVersions(a, b).sign, sign, reason: '$a $b');
      expect(comparePluginVersions(b, a).sign, -sign, reason: '$b $a');
    }
  });
}
