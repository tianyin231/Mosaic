import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/app/plugins/installed_plugins.dart';
import 'package:mosaic/app/plugins/plugin_folders.dart';
import 'package:mosaic/app/plugins/plugin_icons.dart';
import 'package:mosaic/app/plugins/plugin_manifest.dart';
import 'package:mosaic/app/plugins/plugin_module.dart';
import 'package:mosaic/app/plugins/plugin_package.dart';
import 'package:mosaic/core/log/log.dart';
import 'package:mosaic/core/module/plugin_info.dart';
import 'package:mosaic/core/module/plugin_logs.dart';
import 'package:mosaic/core/module/plugin_manager.dart';
import 'package:mosaic/core/platform/notification_access.dart';
import 'package:mosaic/l10n/l10n.dart';

final _log = appLogger('plugins');

/// [PluginManager] 的实现：插件管理页（模块）通过接口用，真正的活在 [PluginInstaller]
class AppPluginManager implements PluginManager {
  AppPluginManager(this._ref);

  final Ref _ref;

  final AppLocalizations _l10n = lookupAppLocalizations(
    appSupportedLocales.first,
  );

  PluginInstaller get _installer => _ref.read(pluginInstallerProvider);

  @override
  Future<PluginCandidate> inspect(PluginSource source) async {
    try {
      final package = switch (source) {
        PluginFolder(:final path) => await PluginPackage.fromDirectory(
          Directory(path),
          _l10n,
        ),
        PluginZip(:final bytes) => PluginPackage.fromZip(bytes, _l10n),
      };
      final m = package.manifest;
      _installer.checkId(m.id);
      return PluginCandidate(
        id: m.id,
        name: m.name,
        description: m.description,
        icon: pluginIcon(m.icon),
        info: m.info,
        installed: _installedInfo(m.id),
        payload: package,
      );
    } on PluginFormatException catch (e) {
      throw PluginImportException(e.message);
    } on FileSystemException {
      throw PluginImportException(_l10n.shell_pluginFolderUnreadable);
    }
  }

  PluginInfo? _installedInfo(String id) {
    for (final PluginModule m in _ref.read(installedPluginsProvider)) {
      if (m.id == id) return m.pluginInfo;
    }
    return null;
  }

  @override
  Future<void> install(PluginCandidate candidate) async {
    final package = candidate.payload as PluginPackage;
    try {
      await _installer.install(package);
    } on PluginFormatException catch (e) {
      throw PluginImportException(e.message);
    } on FileSystemException {
      throw PluginImportException(_l10n.shell_pluginWriteFailed);
    }
    // 要发通知、放声音的插件：用户刚同意了这个权限，顺手向系统申请（安卓 13 及以上，ADR-0019）。
    // 放声音时通知栏、锁屏上的播放控制也要这个权限（ADR-0020）。
    // 不在插件发通知时申请：那时候用户不一定在看，弹框会莫名其妙
    final permissions = package.manifest.permissions;
    if (permissions.contains(PluginPermission.notification) ||
        permissions.contains(PluginPermission.audio)) {
      try {
        await _ref.read(notificationAccessProvider).request();
      } on Object catch (e, s) {
        // 插件已经装好了，不能因为这个说「装失败」
        _log.warning('申请通知权限失败', e, s);
      }
    }
  }

  @override
  Future<void> uninstall(String id, {required bool deleteData}) async {
    // 先断开：不然正在对文件夹的自动刷新可能在卸载以后又把它装回来
    await disconnect(id);
    await _installer.uninstall(id, deleteData: deleteData);
  }

  @override
  Future<void> removeBroken(String folder) => _installer.removeBroken(folder);

  PluginFoldersController get _folders =>
      _ref.read(pluginFoldersController.notifier);

  @override
  Future<void> connect(String id, String path) async {
    if (_installedInfo(id) == null) {
      throw ArgumentError.value(id, 'id', '没有装这个脚本插件');
    }
    await _folders.connect(id, path);
    _ref
        .read(pluginLogBookProvider)
        .add(id, PluginLogLevel.info, _l10n.shell_pluginLogConnected(path));
    _log.info('插件 $id 连接了文件夹');
  }

  @override
  Future<void> disconnect(String id) => _folders.disconnect(id);

  @override
  Future<String> create({
    required String parent,
    required String id,
    required String name,
  }) async {
    final separator = Platform.pathSeparator;
    final dir = Directory(
      parent.endsWith('/') || parent.endsWith(separator)
          ? '$parent$id'
          : '$parent$separator$id',
    );
    try {
      final package = PluginPackage.parse(
        fillPluginTemplate(
          await _ref.read(pluginTemplateProvider)(),
          id: id,
          name: name,
        ),
        _l10n,
      );
      _installer.checkId(id);
      // 同一个 id 的会被换掉：用户自己的插件不能因为「新建」没了
      if (_installedInfo(id) != null) {
        throw PluginImportException(_l10n.shell_pluginCreateInstalled(id));
      }
      if (await dir.exists() && !await dir.list().isEmpty) {
        throw PluginImportException(
          _l10n.shell_pluginCreateFolderTaken(dir.path),
        );
      }
      await dir.create(recursive: true);
      for (final MapEntry(key: file, value: text) in package.files.entries) {
        await File('${dir.path}$separator$file')
            .writeAsString(text, flush: true);
      }
      await _installer.install(package);
    } on PluginFormatException catch (e) {
      throw PluginImportException(e.message);
    } on FileSystemException {
      throw PluginImportException(_l10n.shell_pluginCreateWriteFailed);
    }
    await connect(id, dir.path);
    _log.info('新建了插件 $id');
    return dir.path;
  }
}
