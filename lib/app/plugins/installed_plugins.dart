import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/app/plugins/engine/js_engine.dart';
import 'package:mosaic/app/plugins/plugin_fetch.dart';
import 'package:mosaic/app/plugins/plugin_instance.dart';
import 'package:mosaic/app/plugins/plugin_manifest.dart';
import 'package:mosaic/app/plugins/plugin_module.dart';
import 'package:mosaic/app/plugins/plugin_package.dart';
import 'package:mosaic/app/plugins/plugin_store.dart';
import 'package:mosaic/app/plugins/plugin_toast.dart';
import 'package:mosaic/core/log/log.dart';
import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/core/module/module_layout.dart';
import 'package:mosaic/core/module/module_providers.dart';
import 'package:mosaic/core/module/module_registry.dart';
import 'package:mosaic/core/module/module_runtime.dart';
import 'package:mosaic/l10n/l10n.dart';

final _log = appLogger('plugins');

/// 编译进 App 的原生插件。启动时用 `module_list.dart` 的清单覆盖
final nativeModulesProvider = Provider<List<AppModule>>(
  (ref) =>
      throw UnimplementedError('nativeModulesProvider 需要在 ProviderScope 里覆盖'),
);

/// 脚本插件存在哪。启动时覆盖
final pluginStoreProvider = Provider<PluginStore>(
  (ref) =>
      throw UnimplementedError('pluginStoreProvider 需要在 ProviderScope 里覆盖'),
);

/// 启动时读到的、装好的脚本插件。启动时覆盖
final initialPluginsProvider = Provider<List<InstalledPlugin>>(
  (ref) => const [],
);

/// 完整的模块注册表 = 原生插件 + 装好的脚本插件。
/// main.dart 用它覆盖 [moduleRegistryProvider]；装、卸、换插件时会重新算
ModuleRegistry buildModuleRegistry(Ref ref) => ModuleRegistry([
  ...ref.watch(nativeModulesProvider),
  ...ref.watch(installedPluginsProvider),
]);

/// 装好的脚本插件。会变：装、换、卸见 [PluginInstaller]
final installedPluginsProvider =
    NotifierProvider<InstalledPluginsController, List<PluginModule>>(
      InstalledPluginsController.new,
    );

/// 只管「现在有哪些」。模块注册表依赖它，所以它不能反过来用模块运行时（会循环依赖），
/// 要动运行时的操作都在 [PluginInstaller] 里
class InstalledPluginsController extends Notifier<List<PluginModule>> {
  late PluginServices _services;

  @override
  List<PluginModule> build() {
    _services = PluginServices(
      l10n: lookupAppLocalizations(appSupportedLocales.first),
      createEngine: ref.read(jsEngineFactoryProvider),
      fetch: ref.read(pluginFetcherProvider),
      toast: ref.read(pluginToastProvider),
    );
    final taken = {for (final m in ref.read(nativeModulesProvider)) m.id};
    final modules = <PluginModule>[];
    for (final p in ref.read(initialPluginsProvider)) {
      // 以后的版本加了同名的原生插件：以原生的为准，不能让 App 启动不了
      if (taken.contains(p.manifest.id)) {
        _log.warning('插件 ${p.manifest.id} 和自带的插件重名，不加载');
      } else {
        modules.add(PluginModule(p, _services));
      }
    }
    return modules;
  }

  /// 加一个；同一个 id 已经有了就换掉，位置不变
  void put(InstalledPlugin plugin) {
    final module = PluginModule(plugin, _services);
    state = state.any((m) => m.id == module.id)
        ? [for (final m in state) m.id == module.id ? module : m]
        : [...state, module];
  }

  void remove(String id) => state = [
    for (final m in state)
      if (m.id != id) m,
  ];
}

/// 装、换、卸、重新启动脚本插件。**马上生效，不用重启 App**（ADR-0015）
final pluginInstallerProvider = Provider<PluginInstaller>(PluginInstaller.new);

class PluginInstaller {
  PluginInstaller(this._ref);

  final Ref _ref;

  /// 排队做，不会两个同时改文件
  Future<void> _queue = Future.value();

  ModuleRuntime get _runtime => _ref.read(moduleRuntimeProvider);

  InstalledPluginsController get _installed =>
      _ref.read(installedPluginsProvider.notifier);

  /// 装一个插件；同一个 id 已经装了就换成新的，存的数据保留，原来关着的还是关着。
  /// 新装的一定是开着的。和原生插件重名时抛 [PluginFormatException]
  Future<void> install(PluginPackage package) => _enqueue(() async {
    final id = package.manifest.id;
    if (_ref.read(nativeModulesProvider).any((m) => m.id == id)) {
      throw PluginFormatException(
        lookupAppLocalizations(appSupportedLocales.first)
            .shell_pluginIdTaken(id),
      );
    }
    final plugin = await _ref.read(pluginStoreProvider).install(package);
    await _runtime.disposeModule(id);
    final isNew = !_ref.read(installedPluginsProvider).any((m) => m.id == id);
    _installed.put(plugin);
    _ref.invalidate(moduleReadyProvider(id));
    // 以前关掉、又卸载了的，设置里还记着「关着」：重新装上却什么都看不到，会以为没装好
    if (isNew) {
      await _ref.read(moduleLayoutProvider.notifier).setEnabled(id, true);
    }
    _log.info('装好了插件 $id ${package.manifest.version}');
  });

  /// 卸载：停下来、从 App 里拿走、删掉文件。它存的数据先留着（P4-3 再决定怎么问用户）
  Future<void> uninstall(String id) => _enqueue(() async {
    await _runtime.disposeModule(id);
    _installed.remove(id);
    _ref.invalidate(moduleReadyProvider(id));
    await _ref.read(pluginStoreProvider).uninstall(id);
    _log.info('卸载了插件 $id');
  });

  /// 重新启动一个插件（停下来以后用）
  Future<void> restart(String id) => _enqueue(() async {
    await _runtime.disposeModule(id);
    _ref.invalidate(moduleReadyProvider(id));
  });

  Future<void> _enqueue(Future<void> Function() action) {
    final result = _queue.then((_) => action());
    // 排在后面的不受影响，但错误不能悄悄没了（调用的人可能没等结果）
    _queue = result.then(
      (_) {},
      onError: (Object e, StackTrace s) => _log.warning('插件操作失败', e, s),
    );
    return result;
  }
}
