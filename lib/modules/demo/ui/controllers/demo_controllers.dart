import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/module/module_providers.dart';
import 'package:mosaic/core/services/settings/settings.dart';
import 'package:mosaic/modules/demo/data/demo_init_log.dart';
import 'package:mosaic/modules/demo/domain/demo_items.dart';

/// 示例模块用到的设置键（自动带 `demo.` 前缀）
abstract final class DemoSettingKeys {
  static const String count = 'count';
  static const String failInit = 'failInit';
}

/// 计数器：保存在设置 `demo.count` 里，重启后还在。
///
/// 页面、首页小组件、命令（`ProviderScope.containerOf(context)`）共用同一个。
final demoCounterProvider = NotifierProvider<DemoCounterController, int>(
  DemoCounterController.new,
);

class DemoCounterController extends Notifier<int> {
  ScopedSettings get _settings =>
      ref.read(moduleContextProvider(demoModuleId)).settings;

  @override
  int build() =>
      ref
          .watch(moduleContextProvider(demoModuleId))
          .settings
          .getInt(DemoSettingKeys.count) ??
      0;

  Future<void> increment() async {
    state = state + 1;
    await _settings.setInt(DemoSettingKeys.count, state);
  }

  Future<void> reset() async {
    state = 0;
    await _settings.remove(DemoSettingKeys.count);
  }
}

/// 「初始化时故意失败」开关（设置 `demo.failInit`）。只影响**下一次**初始化
final demoFailInitProvider = NotifierProvider<DemoFailInitController, bool>(
  DemoFailInitController.new,
);

class DemoFailInitController extends Notifier<bool> {
  @override
  bool build() =>
      ref
          .watch(moduleContextProvider(demoModuleId))
          .settings
          .getBool(DemoSettingKeys.failInit) ??
      false;

  Future<void> set(bool value) async {
    state = value;
    await ref
        .read(moduleContextProvider(demoModuleId))
        .settings
        .setBool(DemoSettingKeys.failInit, value);
  }
}

/// 最近几次初始化的时间（从旧到新，UTC），从数据目录里的记录读。
///
/// 页面打开时模块已经初始化好（外壳的 ModuleGate 保证），所以读到的一定包含这一次
final demoInitLogProvider = FutureProvider.autoDispose<List<DateTime>>(
  (ref) =>
      DemoInitLog(ref.watch(moduleContextProvider(demoModuleId)).dataDir)
          .read(),
  retry: (_, _) => null,
);
