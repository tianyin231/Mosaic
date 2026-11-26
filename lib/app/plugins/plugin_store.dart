import 'dart:io';

import 'package:flutter/foundation.dart' show FlutterError;
import 'package:flutter/services.dart';

import 'package:mosaic/app/plugins/plugin_manifest.dart';
import 'package:mosaic/core/log/log.dart';

final _log = appLogger('plugins');

/// 装好的一个插件：说明 + 文件夹
class InstalledPlugin {
  InstalledPlugin(this.manifest, this.dir);

  final PluginManifest manifest;
  final Directory dir;

  File get ui => File('${dir.path}${Platform.pathSeparator}ui.rfwtxt');
  File get script => File('${dir.path}${Platform.pathSeparator}main.js');
}

/// 插件放在 `<应用数据目录>/plugins/<id>/`（插件验证 spike）。
/// 导入 = 把插件文件夹复制进来；**重启 App 后生效**（验证版不做热加载）
class PluginStore {
  PluginStore(this.root);

  final Directory root;

  static const files = ['plugin.json', 'ui.rfwtxt', 'main.js'];
  static const samples = ['counter', 'weather', 'quote'];

  /// 读出所有装好的插件；有问题的跳过并记日志
  Future<List<InstalledPlugin>> loadAll() async {
    if (!await root.exists()) return const [];
    final out = <InstalledPlugin>[];
    await for (final e in root.list()) {
      if (e is! Directory) continue;
      try {
        final m = PluginManifest.parse(
          await File('${e.path}${Platform.pathSeparator}plugin.json')
              .readAsString(),
        );
        out.add(InstalledPlugin(m, e));
      } on Object catch (err) {
        _log.warning('插件 ${e.path} 读不出来', err);
      }
    }
    out.sort((a, b) => a.manifest.id.compareTo(b.manifest.id));
    return out;
  }

  /// 从一个文件夹导入。返回插件说明；格式不对时抛 [FormatException]
  Future<PluginManifest> importFrom(Directory src) async {
    final sep = Platform.pathSeparator;
    final manifest = PluginManifest.parse(
      await File('${src.path}${sep}plugin.json').readAsString(),
    );
    final texts = <String, String>{};
    for (final f in files) {
      final file = File('${src.path}$sep$f');
      if (await file.exists()) texts[f] = await file.readAsString();
    }
    await _write(manifest.id, texts);
    return manifest;
  }

  /// 装一个打包在 App 里的示例插件
  Future<PluginManifest> installSample(String name) async {
    final texts = <String, String>{};
    for (final f in files) {
      try {
        texts[f] = await rootBundle.loadString('assets/plugins/$name/$f');
      } on FlutterError {
        // 这个示例没有这个文件
      }
    }
    final manifest = PluginManifest.parse(texts['plugin.json']!);
    await _write(manifest.id, texts);
    return manifest;
  }

  Future<void> uninstall(String id) async {
    final dir = Directory('${root.path}${Platform.pathSeparator}$id');
    if (await dir.exists()) await dir.delete(recursive: true);
  }

  Future<void> _write(String id, Map<String, String> texts) async {
    final dir = Directory('${root.path}${Platform.pathSeparator}$id');
    await dir.create(recursive: true);
    for (final MapEntry(:key, :value) in texts.entries) {
      await File('${dir.path}${Platform.pathSeparator}$key')
          .writeAsString(value);
    }
  }
}
