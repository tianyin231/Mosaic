import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rfw/rfw.dart';

import 'package:mosaic/app/plugins/plugin_icons.dart';
import 'package:mosaic/app/plugins/plugin_package.dart';
import 'package:mosaic/app/plugins/plugin_widgets.dart';

import '../../helpers/plugins.dart';

/// 文档（docs/plugins/）和代码要一致：例子能导入，列出来的组件、图标一个不多一个不少
void main() {
  String doc(String name) => File('docs/plugins/$name').readAsStringSync();

  /// 文档里的代码块：（语言，内容）
  List<(String, String)> blocks(String text) {
    final out = <(String, String)>[];
    String? lang;
    final lines = <String>[];
    for (final line in text.split('\n')) {
      if (!line.startsWith('```')) {
        if (lang != null) lines.add(line);
      } else if (lang == null) {
        lang = line.substring(3).trim();
      } else {
        out.add((lang, lines.join('\n')));
        lang = null;
        lines.clear();
      }
    }
    return out;
  }

  Set<String> quoted(String text) => {
    for (final m in RegExp('`([A-Za-z]+)`').allMatches(text)) m.group(1)!,
  };

  String between(String text, String from, String to) {
    final start = text.indexOf(from) + from.length;
    return text.substring(start, text.indexOf(to, start));
  }

  test('README 里的例子能导入', () {
    final all = blocks(doc('README.md'));
    final p = PluginPackage.parse({
      'plugin.json': all.firstWhere((b) => b.$1 == 'json').$2,
      'ui.rfwtxt': all.firstWhere((b) => b.$2.startsWith('import core')).$2,
      'main.js': all.firstWhere((b) => b.$1 == 'js').$2,
    }, pluginL10n);
    expect(p.manifest.id, 'counter');
  });

  test('示例插件都能导入', () async {
    for (final dir in [
      'assets/plugins/counter',
      'assets/plugins/quote',
      'assets/plugins/weather',
      'docs/plugins/examples/notes',
      'docs/plugins/examples/photos',
      'docs/plugins/examples/pomodoro',
      'docs/plugins/examples/reminder',
      'docs/plugins/examples/noise',
      'docs/plugins/examples/wordcount',
    ]) {
      final p = await PluginPackage.fromDirectory(Directory(dir), pluginL10n);
      expect(dir, endsWith('/${p.manifest.id}'));
      expect(pluginIcons, contains(p.manifest.icon));
    }
  });

  test('图标表一致', () {
    expect(
      quoted(between(doc('ui.md'), '## 图标', 'plugin.json')),
      pluginIcons.keys.toSet(),
    );
  });

  test('core 组件表一致', () {
    expect(
      quoted(between(doc('ui.md'), '## core 组件', '**去掉的三个')),
      pluginCoreWidgets().widgets.keys.toSet(),
    );
    final removed = createCoreWidgets().widgets.keys.toSet().difference(
      pluginCoreWidgets().widgets.keys.toSet(),
    );
    expect(removed, {'Image', 'Container', 'Icon'});
  });

  test('mosaic 组件表一致', () {
    final table = between(doc('ui.md'), '## mosaic 组件', '`TextField` 自己记着');
    final names = {
      for (final m in RegExp(r'^\| `(\w+)`', multiLine: true).allMatches(table))
        m.group(1)!,
    };
    expect(names, pluginMosaicWidgets().widgets.keys.toSet());
  });
}
