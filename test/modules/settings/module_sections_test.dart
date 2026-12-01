import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/core/module/module_layout.dart';
import 'package:mosaic/design/components/settings_rows.dart';
import 'package:mosaic/modules/home/home_module.dart';
import 'package:mosaic/modules/settings/settings_module.dart';

import '../../helpers/fake_module.dart';
import 'settings_harness.dart';

/// 带设置分区的假模块
class _ModuleWithSettings extends FakeModule {
  _ModuleWithSettings(super.id);

  @override
  Widget? buildSettingsSection(BuildContext context) => SettingsGroup(
    title: '$id 的设置',
    children: [SettingsRow(label: '$id 的选项')],
  );
}

void main() {
  testWidgets('打开着的模块的设置分区显示在「插件」后面；不会因此初始化模块', (tester) async {
    final music = _ModuleWithSettings('music');
    final files = FakeModule('files');
    final c = await pumpSettings(
      tester,
      size: const Size(800, 3000),
      modules: [const HomeModule(), music, files, const SettingsModule()],
    );
    expect(find.text('music 的设置'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('music 的设置')).dy,
      greaterThan(tester.getTopLeft(find.text('管理插件')).dy),
    );
    expect(
      tester.getTopLeft(find.text('music 的设置')).dy,
      lessThan(tester.getTopLeft(find.text('关于')).dy),
    );
    expect(music.initCount, 0);

    // 关掉模块，分区跟着消失
    await c.read(moduleLayoutProvider.notifier).setEnabled('music', false);
    await tester.pumpAndSettle();
    expect(find.text('music 的设置'), findsNothing);
  });
}
