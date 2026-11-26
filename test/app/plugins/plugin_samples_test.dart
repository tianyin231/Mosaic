import 'dart:io';

import 'package:flutter_js/flutter_js.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rfw/formats.dart' show parseLibraryFile;
import 'package:rfw/rfw.dart';

import 'package:mosaic/app/plugins/plugin_manifest.dart';
import 'package:mosaic/app/plugins/plugin_widgets.dart';

import '../../helpers/theme_harness.dart';

void main() {
  for (final name in ['counter', 'weather', 'quote']) {
    test('示例插件 $name：说明和界面文件都能解析', () {
      final m = PluginManifest.parse(
        File('assets/plugins/$name/plugin.json').readAsStringSync(),
      );
      expect(m.id, name);
      final lib = parseLibraryFile(
        File('assets/plugins/$name/ui.rfwtxt').readAsStringSync(),
      );
      final names = [for (final w in lib.widgets) w.name];
      expect(names, contains('HomeWidget'));
      if (m.page) expect(names, contains('Page'));
    });
  }

  testWidgets('界面用我们的组件画出来，事件能传出来', (tester) async {
    final rt = Runtime()
      ..update(const LibraryName(['core']), safeCoreWidgets())
      ..update(const LibraryName(['mosaic']), mosaicWidgets())
      ..update(
        const LibraryName(['plugin']),
        parseLibraryFile(
          File('assets/plugins/counter/ui.rfwtxt').readAsStringSync(),
        ),
      );
    final data = DynamicContent({'count': 41, 'hint': '已经点了 41 下'});
    final events = <String>[];
    await pumpThemed(
      tester,
      RemoteWidget(
        runtime: rt,
        data: data,
        widget: const FullyQualifiedWidgetName(
          LibraryName(['plugin']),
          'HomeWidget',
        ),
        onEvent: (name, args) => events.add('$name ${args['by']}'),
      ),
    );
    expect(find.text('41'), findsOneWidget);
    await tester.tap(find.text('加一'));
    expect(events, ['add 1']);
    data.update('count', 42);
    await tester.pump();
    expect(find.text('42'), findsOneWidget);
  });

  test('QuickJS 在测试环境里能不能用', () {
    final js = getJavascriptRuntime(xhr: false);
    final r = js.evaluate('1 + 2');
    expect(r.stringResult, '3');
    js.dispose();
  });
}
