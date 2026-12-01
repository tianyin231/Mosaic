import 'dart:io';

import 'package:flutter/foundation.dart';

import 'package:mosaic/app/plugins/plugin_manifest.dart';
import 'package:mosaic/app/plugins/plugin_ui.dart';
import 'package:mosaic/l10n/l10n.dart';

/// 一个插件的全部内容（还没装）：说明 + 各个文件的文字。
///
/// 从哪来都一样（文件夹、打包的示例，以后还有 zip）：先变成它，检查过了再装。
@immutable
class PluginPackage {
  const PluginPackage._(this.manifest, this.files);

  /// 检查并组成一个包；不对时抛 [PluginFormatException]
  factory PluginPackage.parse(
    Map<String, String> files,
    AppLocalizations l10n,
  ) {
    final json = files[manifestFile];
    if (json == null) {
      throw PluginFormatException(l10n.shell_pluginMissingFile(manifestFile));
    }
    final manifest = PluginManifest.parse(json, l10n);
    final ui = files[uiFile];
    if (ui != null) {
      parsePluginUi(ui, manifest, l10n);
    } else if (manifest.page || manifest.homeWidget != null) {
      throw PluginFormatException(l10n.shell_pluginMissingFile(uiFile));
    }
    return PluginPackage._(manifest, {
      for (final name in fileNames)
        if (files[name] != null) name: files[name]!,
    });
  }

  /// 读一个文件夹
  static Future<PluginPackage> fromDirectory(
    Directory dir,
    AppLocalizations l10n,
  ) async {
    final files = <String, String>{};
    for (final name in fileNames) {
      final file = File('${dir.path}${Platform.pathSeparator}$name');
      if (await file.exists()) files[name] = await file.readAsString();
    }
    return PluginPackage.parse(files, l10n);
  }

  static const String manifestFile = 'plugin.json';
  static const String uiFile = 'ui.rfwtxt';
  static const String scriptFile = 'main.js';
  static const List<String> fileNames = [manifestFile, uiFile, scriptFile];

  final PluginManifest manifest;

  /// 文件名 → 内容，只有 [fileNames] 里的
  final Map<String, String> files;
}
