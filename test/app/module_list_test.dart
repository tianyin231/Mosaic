import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/module_list.dart';
import 'package:mosaic/core/module/app_module.dart';

import '../helpers/theme_harness.dart';

void main() {
  testWidgets('内置模块都是原生插件，都有插件说明（名字和一句话介绍）', (tester) async {
    late BuildContext context;
    await pumpThemed(
      tester,
      Builder(
        builder: (c) {
          context = c;
          return const SizedBox();
        },
      ),
    );
    for (final m in builtInModules()) {
      expect(m.pluginInfo.kind, PluginKind.native, reason: m.id);
      expect(m.title(context), isNotEmpty, reason: m.id);
      expect(m.description(context), isNotEmpty, reason: m.id);
    }
  });
}
