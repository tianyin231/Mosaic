import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/core/module/module_layout.dart';
import 'package:mosaic/core/module/module_providers.dart';
import 'package:mosaic/core/services/settings/key_value_store.dart';

import '../../helpers/app_harness.dart';
import '../../helpers/fake_module.dart';

void main() {
  List<FakeModule> modules() => [
    FakeModule('home', canDisable: false),
    FakeModule('music'),
    FakeModule('files'),
    FakeModule('lab', enabledByDefault: false),
  ];

  test('第一次运行：按登记顺序，默认关闭的模块是关着的', () {
    final c = testContainer(modules: modules());
    final layout = c.read(moduleLayoutProvider);
    expect(layout.order, ['home', 'music', 'files', 'lab']);
    expect(layout.enabledOrder, ['home', 'music', 'files']);
    expect(c.read(enabledModulesProvider).map((m) => m.id), [
      'home',
      'music',
      'files',
    ]);
  });

  test('开关和顺序会保存，重启后恢复', () async {
    final store = MemoryKeyValueStore();
    final c1 = testContainer(modules: modules(), store: store);
    final controller = c1.read(moduleLayoutProvider.notifier);
    await controller.setEnabled('music', false);
    await controller.setEnabled('lab', true);
    await controller.move('files', 0);
    expect(store.get('shell.moduleOrder'), ['files', 'home', 'music', 'lab']);
    expect(store.get('shell.disabledModules'), ['music']);

    final c2 = testContainer(modules: modules(), store: store);
    final layout = c2.read(moduleLayoutProvider);
    expect(layout.order, ['files', 'home', 'music', 'lab']);
    expect(layout.enabledOrder, ['files', 'home', 'lab']);
  });

  test('整体换顺序：必须正好是全部模块', () async {
    final store = MemoryKeyValueStore();
    final c = testContainer(modules: modules(), store: store);
    final controller = c.read(moduleLayoutProvider.notifier);
    await controller.setOrder(['lab', 'files', 'music', 'home']);
    expect(c.read(moduleLayoutProvider).order, [
      'lab',
      'files',
      'music',
      'home',
    ]);
    expect(store.get('shell.moduleOrder'), ['lab', 'files', 'music', 'home']);
    expect(
      () => controller.setOrder(['lab', 'files', 'music']),
      throwsArgumentError,
    );
    expect(
      () => controller.setOrder(['lab', 'files', 'music', 'nope']),
      throwsArgumentError,
    );
  });

  test('核心模块不能关', () async {
    final c = testContainer(modules: modules());
    expect(
      () => c.read(moduleLayoutProvider.notifier).setEnabled('home', false),
      throwsStateError,
    );
    expect(c.read(moduleLayoutProvider).isEnabled('home'), isTrue);
  });

  test('新加的模块排到最后；已经删掉的模块从保存的顺序里忽略', () {
    final store = MemoryKeyValueStore({
      'shell.moduleOrder': ['music', 'old', 'home'],
      'shell.disabledModules': ['old', 'music'],
    });
    final c = testContainer(modules: modules(), store: store);
    final layout = c.read(moduleLayoutProvider);
    expect(layout.order, ['music', 'home', 'files', 'lab']);
    expect(layout.disabled, {'music', 'lab'});
  });

  test('保存的数据被改坏了（重复、核心模块被标成关闭）也能正常恢复', () {
    final store = MemoryKeyValueStore({
      'shell.moduleOrder': ['music', 'music', 'home'],
      'shell.disabledModules': ['home'],
    });
    final c = testContainer(modules: modules(), store: store);
    final layout = c.read(moduleLayoutProvider);
    expect(layout.order, ['music', 'home', 'files', 'lab']);
    expect(layout.isEnabled('home'), isTrue);
  });

  test('恢复默认', () async {
    final store = MemoryKeyValueStore();
    final c = testContainer(modules: modules(), store: store);
    final controller = c.read(moduleLayoutProvider.notifier);
    await controller.move('lab', 0);
    await controller.setEnabled('files', false);
    await controller.reset();
    expect(c.read(moduleLayoutProvider).order, [
      'home',
      'music',
      'files',
      'lab',
    ]);
    expect(c.read(moduleLayoutProvider).disabled, {'lab'});
    expect(store.keys, isEmpty);
  });
}
