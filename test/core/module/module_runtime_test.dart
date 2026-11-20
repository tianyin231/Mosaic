import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/core/module/module_layout.dart';
import 'package:mosaic/core/module/module_providers.dart';

import '../../helpers/app_harness.dart';
import '../../helpers/fake_module.dart';

void main() {
  test('第一次用到才初始化，同时多次请求只初始化一次', () async {
    final music = FakeModule('music');
    final c = testContainer(modules: [music]);
    final runtime = c.read(moduleRuntimeProvider);
    expect(music.initCount, 0);

    await Future.wait([
      runtime.ensureInitialized('music'),
      runtime.ensureInitialized('music'),
    ]);
    await runtime.ensureInitialized('music');
    expect(music.initCount, 1);
    expect(runtime.isReady('music'), isTrue);
  });

  test('初始化前建好模块的数据目录，并交给模块它自己的设置', () async {
    final music = FakeModule('music');
    final c = testContainer(modules: [music]);
    await c.read(moduleRuntimeProvider).ensureInitialized('music');

    final ctx = music.context!;
    expect(ctx.dataDir.existsSync(), isTrue);
    expect(ctx.dataDir.path, contains('modules'));
    expect(ctx.settings.namespace, 'music');
    expect(ctx.log.fullName, 'module.music');
  });

  test('初始化失败后可以重试', () async {
    final music = FakeModule('music', failInitTimes: 1);
    final c = testContainer(modules: [music]);
    final runtime = c.read(moduleRuntimeProvider);
    await expectLater(runtime.ensureInitialized('music'), throwsException);
    expect(runtime.isReady('music'), isFalse);

    await runtime.ensureInitialized('music');
    expect(music.initCount, 2);
    expect(runtime.isReady('music'), isTrue);
  });

  test('模块被关掉时释放；再打开时重新初始化', () async {
    final music = FakeModule('music');
    final c = testContainer(modules: [music]);
    final runtime = c.read(moduleRuntimeProvider);
    await runtime.ensureInitialized('music');

    await c.read(moduleLayoutProvider.notifier).setEnabled('music', false);
    await pumpEventQueue();
    expect(music.disposeCount, 1);
    expect(runtime.isReady('music'), isFalse);

    await c.read(moduleLayoutProvider.notifier).setEnabled('music', true);
    await c.read(moduleReadyProvider('music').future);
    expect(music.initCount, 2);
  });

  test('没初始化过的模块被关掉时，不调用 dispose', () async {
    final music = FakeModule('music');
    final c = testContainer(modules: [music]);
    c.read(moduleRuntimeProvider);
    await c.read(moduleLayoutProvider.notifier).setEnabled('music', false);
    await pumpEventQueue();
    expect(music.disposeCount, 0);
  });

  test('App 退出（容器释放）时释放所有已初始化的模块', () async {
    final music = FakeModule('music');
    final files = FakeModule('files');
    final c = testContainer(modules: [music, files]);
    await c.read(moduleRuntimeProvider).ensureInitialized('music');
    c.dispose();
    await pumpEventQueue();
    expect(music.disposeCount, 1);
    expect(files.disposeCount, 0);
  });
}
