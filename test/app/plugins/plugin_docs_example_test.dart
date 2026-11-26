import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rfw/formats.dart' show parseLibraryFile;

import 'package:mosaic/app/plugins/plugin_manifest.dart';
import 'package:mosaic/app/plugins/plugin_store.dart';

/// 文档里的例子（便签）：能解析、能导入
void main() {
  test('docs/plugins/examples/notes 能导入', () async {
    const src = 'docs/plugins/examples/notes';
    PluginManifest.parse(File('$src/plugin.json').readAsStringSync());
    parseLibraryFile(File('$src/ui.rfwtxt').readAsStringSync());
    final tmp = Directory.systemTemp.createTempSync('mosaic_import_');
    addTearDown(() => tmp.deleteSync(recursive: true));
    final store = PluginStore(tmp);
    final m = await store.importFrom(Directory(src));
    expect(m.id, 'notes');
    expect((await store.loadAll()).single.manifest.name, '便签');
  });
}
