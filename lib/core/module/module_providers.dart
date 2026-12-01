import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/log/log.dart';
import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/core/module/module_context.dart';
import 'package:mosaic/core/module/module_layout.dart';
import 'package:mosaic/core/module/module_registry.dart';
import 'package:mosaic/core/module/module_runtime.dart';
import 'package:mosaic/core/services/app_paths.dart';
import 'package:mosaic/core/services/settings/settings.dart';

/// 某个模块的工具箱：`ref.watch(moduleContextProvider('music'))`。
final moduleContextProvider = Provider.family<ModuleContext, String>((ref, id) {
  return ModuleContext(
    moduleId: id,
    dataDir: ref.watch(appPathsProvider).moduleDir(id),
    settings: ref.watch(settingsServiceProvider).scope(id),
    log: appLogger('module.$id'),
  );
});

/// 打开着的模块，按用户排的顺序。导航、首页、命令面板都从这里取。
final enabledModulesProvider = Provider<List<AppModule>>((ref) {
  final registry = ref.watch(moduleRegistryProvider);
  final layout = ref.watch(moduleLayoutProvider);
  return [for (final id in layout.enabledOrder) registry.byId(id)!];
});

/// 模块运行时：懒初始化；模块被关掉时自动释放；App 退出时全部释放。
final moduleRuntimeProvider = Provider<ModuleRuntime>((ref) {
  final runtime = ModuleRuntime(
    registry: () => ref.read(moduleRegistryProvider),
    contextFor: (id) => ref.read(moduleContextProvider(id)),
  );
  ref.listen(moduleLayoutProvider, (previous, next) {
    for (final id in next.disabled) {
      if (!(previous?.disabled.contains(id) ?? false)) {
        unawaited(runtime.disposeModule(id));
      }
    }
  });
  ref.onDispose(() => unawaited(runtime.disposeAll()));
  return runtime;
});

/// 某个模块**现在**是不是已经初始化好了。和 [moduleReadyProvider] 不同：watch 它**不会**触发初始化。
/// 外壳用它决定要不要显示模块的挂件
final moduleIsReadyProvider = Provider.family<bool, String>((ref, id) {
  final runtime = ref.watch(moduleRuntimeProvider);
  void changed() => ref.invalidateSelf();
  runtime.changes.addListener(changed);
  ref.onDispose(() => runtime.changes.removeListener(changed));
  return runtime.isReady(id);
});

/// 某个模块是否已经初始化好。页面在显示前 watch 它（见 app/shell/module_gate.dart）。
///
/// 模块被关掉再打开时会重新初始化。失败时不自动重试（避免反复报错），由用户点「重试」。
final moduleReadyProvider = FutureProvider.family<void, String>((ref, id) {
  final enabled = ref.watch(
    moduleLayoutProvider.select((layout) => layout.isEnabled(id)),
  );
  if (!enabled) throw StateError('模块「$id」已经关闭');
  return ref.watch(moduleRuntimeProvider).ensureInitialized(id);
}, retry: (retryCount, error) => null);
