import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/core/module/module_registry.dart';

import '../../helpers/fake_module.dart';

void main() {
  test('按登记顺序保存模块，可以按 id 和路由路径查找', () {
    final registry = ModuleRegistry([FakeModule('music'), FakeModule('files')]);
    expect(registry.modules.map((m) => m.id), ['music', 'files']);
    expect(registry.byId('files')?.id, 'files');
    expect(registry.byId('video'), isNull);
    expect(registry.moduleForPath('/music')?.id, 'music');
    expect(registry.moduleForPath('/music/album/1')?.id, 'music');
    expect(registry.moduleForPath('/musicx'), isNull);
    expect(registry.moduleForPath('/'), isNull);
  });

  test('id 重复时报错', () {
    expect(
      () => ModuleRegistry([FakeModule('music'), FakeModule('music')]),
      throwsArgumentError,
    );
  });

  test('id 格式不对或是保留字时报错', () {
    for (final id in ['Music', 'my-music', '2fa', '', 'shell', 'common']) {
      expect(
        () => ModuleRegistry([FakeModule(id)]),
        throwsArgumentError,
        reason: id,
      );
    }
  });

  test('路由不在自己的前缀下时报错', () {
    expect(
      () => ModuleRegistry([
        FakeModule(
          'music',
          customRoutes: [
            GoRoute(path: '/songs', builder: (_, _) => const SizedBox()),
          ],
        ),
      ]),
      throwsArgumentError,
    );
  });
}
