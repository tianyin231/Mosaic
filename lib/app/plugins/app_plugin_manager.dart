import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/app/plugins/installed_plugins.dart';
import 'package:mosaic/app/plugins/plugin_icons.dart';
import 'package:mosaic/app/plugins/plugin_manifest.dart';
import 'package:mosaic/app/plugins/plugin_module.dart';
import 'package:mosaic/app/plugins/plugin_package.dart';
import 'package:mosaic/core/module/plugin_info.dart';
import 'package:mosaic/core/module/plugin_manager.dart';
import 'package:mosaic/l10n/l10n.dart';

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
    try {
      await _installer.install(candidate.payload as PluginPackage);
    } on PluginFormatException catch (e) {
      throw PluginImportException(e.message);
    } on FileSystemException {
      throw PluginImportException(_l10n.shell_pluginWriteFailed);
    }
  }

  @override
  Future<void> uninstall(String id, {required bool deleteData}) =>
      _installer.uninstall(id, deleteData: deleteData);

  @override
  Future<void> removeBroken(String folder) => _installer.removeBroken(folder);
}
