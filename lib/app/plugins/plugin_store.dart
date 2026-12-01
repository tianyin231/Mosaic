import 'dart:io';

import 'package:flutter/foundation.dart';

import 'package:mosaic/app/plugins/plugin_manifest.dart';
import 'package:mosaic/app/plugins/plugin_package.dart';
import 'package:mosaic/core/log/log.dart';
import 'package:mosaic/l10n/l10n.dart';

final _log = appLogger('plugins');

/// 装好的一个插件：说明 + 放在哪。界面和脚本用到时再读（懒加载）
@immutable
class InstalledPlugin {
  const InstalledPlugin(this.manifest, this.dir);

  final PluginManifest manifest;
  final Directory dir;

  /// 读一个文件，没有时返回 null
  Future<String?> read(String name) async {
    final file = File('${dir.path}${Platform.pathSeparator}$name');
    return await file.exists() ? file.readAsString() : null;
  }
}

/// 装好的脚本插件存在 `<应用数据目录>/plugins/<id>/`。
///
/// 安装时先写到临时文件夹再换过去：中途出错或者 App 被关掉，旧的还在，不会剩下半个插件。
class PluginStore {
  PluginStore(this.root);

  final Directory root;

  static const String _tmp = '.tmp-';
  static const String _old = '.old-';

  String _path(String name) => '${root.path}${Platform.pathSeparator}$name';

  /// 读出所有装好的插件，按 id 排。读不出来的跳过并记日志，不影响别的。
  ///
  /// 启动时调用，**不抛异常**：插件文件夹有问题时当作没有插件，App 照常启动
  Future<List<InstalledPlugin>> loadAll(AppLocalizations l10n) async {
    try {
      return await _loadAll(l10n);
    } on Object catch (e, s) {
      _log.severe('插件文件夹读不出来', e, s);
      return const [];
    }
  }

  Future<List<InstalledPlugin>> _loadAll(AppLocalizations l10n) async {
    if (!await root.exists()) return const [];
    await _cleanUp();
    final out = <InstalledPlugin>[];
    await for (final e in root.list()) {
      if (e is! Directory) continue;
      final name = _nameOf(e);
      if (name.startsWith('.')) continue;
      try {
        final plugin = InstalledPlugin(
          PluginManifest.parse(
            await File(
              '${e.path}${Platform.pathSeparator}${PluginPackage.manifestFile}',
            ).readAsString(),
            l10n,
          ),
          e,
        );
        if (plugin.manifest.id != name) {
          throw StateError('文件夹名和 id（${plugin.manifest.id}）不一样');
        }
        out.add(plugin);
      } on Object catch (err) {
        _log.warning('插件 $name 读不出来，跳过：$err');
      }
    }
    return out..sort((a, b) => a.manifest.id.compareTo(b.manifest.id));
  }

  /// 装一个插件；已经有同一个 id 的就换掉
  Future<InstalledPlugin> install(PluginPackage package) async {
    final id = package.manifest.id;
    final tmp = Directory(_path('$_tmp$id'));
    final old = Directory(_path('$_old$id'));
    final target = Directory(_path(id));
    for (final d in [tmp, old]) {
      if (await d.exists()) await d.delete(recursive: true);
    }
    await tmp.create(recursive: true);
    for (final MapEntry(key: name, value: text) in package.files.entries) {
      await File('${tmp.path}${Platform.pathSeparator}$name')
          .writeAsString(text, flush: true);
    }
    if (await target.exists()) await target.rename(old.path);
    await tmp.rename(target.path);
    if (await old.exists()) await old.delete(recursive: true);
    return InstalledPlugin(package.manifest, target);
  }

  /// 删掉插件的文件（它存的数据在设置里，不动）
  Future<void> uninstall(String id) async {
    final dir = Directory(_path(id));
    if (await dir.exists()) await dir.delete(recursive: true);
  }

  /// 上次安装到一半时剩下的：旧的还原，没写完的删掉
  Future<void> _cleanUp() async {
    await for (final e in root.list()) {
      if (e is! Directory) continue;
      final name = _nameOf(e);
      if (name.startsWith(_tmp)) {
        await e.delete(recursive: true);
      } else if (name.startsWith(_old)) {
        final target = Directory(_path(name.substring(_old.length)));
        if (await target.exists()) {
          await e.delete(recursive: true);
        } else {
          await e.rename(target.path);
        }
      }
    }
  }

  static String _nameOf(Directory d) =>
      d.path.split(RegExp(r'[\\/]')).lastWhere((s) => s.isNotEmpty);
}
