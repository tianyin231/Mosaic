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

  test('插件模板能导入，用到的都是第 1 版就有的', () async {
    final p = await PluginPackage.fromDirectory(
      Directory('docs/plugins/template'),
      pluginL10n,
    );
    expect(p.manifest.id, 'myplugin');
    expect(p.manifest.api, 1);
  });

  // 规则和 tools/dev/plugin_docs/gen_all_in_one.py 一样，改了两边一起改
  test('合成的 all-in-one.md 是最新的（不是的话运行 gen_all_in_one.py）', () {
    String read(String name) =>
        doc(name).replaceAll('\r\n', '\n').replaceFirst(RegExp(r'\n+$'), '');
    const docs = [
      'for-ai.md',
      'README.md',
      'manifest.md',
      'ui.md',
      'api.md',
      'permissions.md',
    ];
    const template = [
      ('plugin.json', 'json'),
      ('ui.rfwtxt', ''),
      ('main.js', 'js'),
    ];
    final templatePart = [
      '# 模板：template/',
      for (final (name, lang) in template)
        '## $name\n\n```$lang\n${read('template/$name')}\n```',
    ].join('\n\n');
    final expected =
        '${['<!-- 合成的文件，不要手改。改了 docs/plugins/ 下的文档或模板以后运行：'
            'python3 tools/dev/plugin_docs/gen_all_in_one.py -->', for (final d in docs) read(d), templatePart].join('\n\n---\n\n')}\n';
    expect(
      doc('all-in-one.md').replaceAll('\r\n', '\n'),
      expected,
      reason: '改了 docs/plugins/ 下的文档：运行 python3 tools/dev/plugin_docs/gen_all_in_one.py',
    );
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
