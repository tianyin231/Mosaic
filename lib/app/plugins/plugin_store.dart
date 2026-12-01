import 'dart:io';

import 'package:flutter/foundation.dart';

import 'package:mosaic/app/plugins/plugin_manifest.dart';
import 'package:mosaic/app/plugins/plugin_package.dart';
import 'package:mosaic/core/log/log.dart';
import 'package:mosaic/core/module/plugin_manager.dart';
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

/// 启动时读到的
@immutable
class PluginLoad {
  const PluginLoad({this.plugins = const [], this.broken = const []});

  final List<InstalledPlugin> plugins;

  /// 读不出来的，插件管理页里列出来
  final List<BrokenPlugin> broken;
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

  /// 读出所有装好的插件，按 id 排；读不出来的说明原因，不影响别的。
  ///
  /// 启动时调用，**不抛异常**：插件文件夹有问题时当作没有插件，App 照常启动
  Future<PluginLoad> loadAll(AppLocalizations l10n) async {
    try {
      return await _loadAll(l10n);
    } on Object catch (e, s) {
      _log.severe('插件文件夹读不出来', e, s);
      return const PluginLoad();
    }
  }

  Future<PluginLoad> _loadAll(AppLocalizations l10n) async {
    if (!await root.exists()) return const PluginLoad();
    await _cleanUp();
    final plugins = <InstalledPlugin>[];
    final broken = <BrokenPlugin>[];
    await for (final e in root.list()) {
      if (e is! Directory) continue;
      final folder = _nameOf(e);
      if (folder.startsWith('.')) continue;
      try {
        final manifest = PluginManifest.parse(
          await File(
            '${e.path}${Platform.pathSeparator}${PluginPackage.manifestFile}',
          ).readAsString(),
          l10n,
        );
        if (manifest.id != folder) {
          throw PluginFormatException(
            l10n.shell_pluginFolderMismatch(manifest.id),
          );
        }
        plugins.add(InstalledPlugin(manifest, e));
      } on Object catch (err) {
        _log.warning('插件 $folder 读不出来，跳过：$err');
        broken.add(
          BrokenPlugin(
            folder: folder,
            reason: err is PluginFormatException
                ? err.message
                : l10n.shell_pluginUnreadable,
          ),
        );
      }
    }
    return PluginLoad(
      plugins: plugins..sort((a, b) => a.manifest.id.compareTo(b.manifest.id)),
      broken: broken..sort((a, b) => a.folder.compareTo(b.folder)),
    );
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

  /// 删掉一个插件的文件夹（它存的数据在设置里，不动）。名字里不能有路径
  Future<void> uninstall(String folder) async {
    if (folder.isEmpty ||
        folder == '.' ||
        folder == '..' ||
        folder.contains(RegExp(r'[\\/:]'))) {
      throw ArgumentError.value(folder, 'folder', '不是插件文件夹的名字');
    }
    final dir = Directory(_path(folder));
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
