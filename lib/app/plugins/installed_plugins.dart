import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/app/plugins/engine/js_engine.dart';
import 'package:mosaic/app/plugins/plugin_fetch.dart';
import 'package:mosaic/app/plugins/plugin_files.dart';
import 'package:mosaic/app/plugins/plugin_instance.dart';
import 'package:mosaic/app/plugins/plugin_manifest.dart';
import 'package:mosaic/app/plugins/plugin_module.dart';
import 'package:mosaic/app/plugins/plugin_notifications.dart';
import 'package:mosaic/app/plugins/plugin_package.dart';
import 'package:mosaic/app/plugins/plugin_store.dart';
import 'package:mosaic/app/plugins/plugin_toast.dart';
import 'package:mosaic/core/log/log.dart';
import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/core/module/module_layout.dart';
import 'package:mosaic/core/module/module_providers.dart';
import 'package:mosaic/core/module/module_registry.dart';
import 'package:mosaic/core/module/module_runtime.dart';
import 'package:mosaic/core/module/plugin_logs.dart';
import 'package:mosaic/core/module/plugin_manager.dart';
import 'package:mosaic/core/services/app_paths.dart';
import 'package:mosaic/core/services/media/media_player.dart';
import 'package:mosaic/core/services/media/playback_coordinator.dart';
import 'package:mosaic/core/services/settings/settings.dart';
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

/// 启动时读到的脚本插件：装好的、读不出来的。启动时覆盖
final initialPluginsProvider = Provider<PluginLoad>(
  (ref) => const PluginLoad(),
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
      copy: ref.read(pluginCopyProvider),
      pickFile: ref.read(pluginFilePickerProvider),
      notifications: ref.read(pluginNotificationsProvider),
      playback: ref.read(playbackCoordinatorProvider),
      // 用到时才读：测试里没有覆盖它时，不放声音就不会出错
      createPlayer: () => ref.read(mediaPlayerFactoryProvider)(),
      logs: ref.read(pluginLogBookProvider),
    );
    final taken = {for (final m in ref.read(nativeModulesProvider)) m.id};
    final modules = <PluginModule>[];
    for (final p in ref.read(initialPluginsProvider).plugins) {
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

/// 读不出来的脚本插件：启动时读到的，加上和原生插件重名的
final brokenPluginsController =
    NotifierProvider<BrokenPluginsController, List<BrokenPlugin>>(
      BrokenPluginsController.new,
    );

class BrokenPluginsController extends Notifier<List<BrokenPlugin>> {
  @override
  List<BrokenPlugin> build() {
    final l10n = lookupAppLocalizations(appSupportedLocales.first);
    final load = ref.read(initialPluginsProvider);
    final taken = {for (final m in ref.read(nativeModulesProvider)) m.id};
    return [
      ...load.broken,
      for (final p in load.plugins)
        if (taken.contains(p.manifest.id))
          BrokenPlugin(
            folder: p.manifest.id,
            reason: l10n.shell_pluginIdTaken(p.manifest.id),
          ),
    ];
  }

  void remove(String folder) => state = [
    for (final b in state)
      if (b.folder != folder) b,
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

  PluginNotifications get _notifications =>
      _ref.read(pluginNotificationsProvider);

  PluginLogBook get _logs => _ref.read(pluginLogBookProvider);

  AppLocalizations get _l10n =>
      lookupAppLocalizations(appSupportedLocales.first);

  /// 装一个插件；同一个 id 已经装了就换成新的，存的数据保留，原来关着的还是关着。
  /// 新装的一定是开着的。和原生插件重名时抛 [PluginFormatException]
  Future<void> install(PluginPackage package) => _enqueue(() async {
    final id = package.manifest.id;
    checkId(id);
    final plugin = await _ref.read(pluginStoreProvider).install(package);
    await _runtime.disposeModule(id);
    final isNew = !_ref.read(installedPluginsProvider).any((m) => m.id == id);
    // 新版本不再要通知权限：旧版本排好的通知取消掉
    if (!package.manifest.permissions.contains(PluginPermission.notification)) {
      await _notifications.cancelAll(id);
    }
    _installed.put(plugin);
    // 原来是读不出来的（比如旧格式），重新装上就好了
    _ref.read(brokenPluginsController.notifier).remove(id);
    _ref.invalidate(moduleReadyProvider(id));
    // 以前关掉、又卸载了的，设置里还记着「关着」：重新装上却什么都看不到，会以为没装好
    if (isNew) {
      await _ref.read(moduleLayoutProvider.notifier).setEnabled(id, true);
    }
    _log.info('装好了插件 $id ${package.manifest.version}');
    // 调试日志里分出「这是新装上的」，改了文件再导入时看得出从哪里开始
    _logs.add(
      id,
      PluginLogLevel.info,
      _l10n.shell_pluginLogInstalled(package.manifest.version),
    );
  });

  /// 和原生插件重名时抛 [PluginFormatException]
  void checkId(String id) {
    if (!_ref.read(nativeModulesProvider).any((m) => m.id == id)) return;
    throw PluginFormatException(
      lookupAppLocalizations(appSupportedLocales.first).shell_pluginIdTaken(id),
    );
  }

  /// 卸载：停下来、从 App 里拿走、删掉文件。
  ///
  /// 它存的数据默认留着，重新装上还在；[deleteData] 为 true 时一起删，**不能恢复**。
  /// 只能卸脚本插件：原生插件的数据绝不能从这里删
  Future<void> uninstall(String id, {bool deleteData = false}) =>
      _enqueue(() async {
        if (!_ref.read(installedPluginsProvider).any((m) => m.id == id)) {
          throw ArgumentError.value(id, 'id', '没有装这个脚本插件');
        }
        await _runtime.disposeModule(id);
        _installed.remove(id);
        _ref.invalidate(moduleReadyProvider(id));
        // 排好的通知不能在卸载以后还弹出来
        await _notifications.cancelAll(id);
        await _ref.read(pluginStoreProvider).uninstall(id);
        _logs.clear(id);
        if (deleteData) await _deleteData(id);
        _log.info('卸载了插件 $id${deleteData ? '，数据也删了' : ''}');
      });

  Future<void> _deleteData(String id) async {
    final settings = _ref.read(settingsServiceProvider).scope(id);
    for (final key in settings.keys) {
      await settings.remove(key);
    }
    final dir = _ref.read(appPathsProvider).moduleDir(id);
    if (await dir.exists()) await dir.delete(recursive: true);
  }

  /// 删掉一个读不出来的插件的文件夹
  Future<void> removeBroken(String folder) => _enqueue(() async {
    final broken = _ref.read(brokenPluginsController);
    if (!broken.any((b) => b.folder == folder)) {
      throw ArgumentError.value(folder, 'folder', '不是读不出来的插件');
    }
    await _ref.read(pluginStoreProvider).uninstall(folder);
    _ref.read(brokenPluginsController.notifier).remove(folder);
    _log.info('删掉了读不出来的插件 $folder');
  });

  /// 重新启动一个插件（停下来以后用）
  Future<void> restart(String id) => _enqueue(() async {
    await _runtime.disposeModule(id);
    _ref.invalidate(moduleReadyProvider(id));
    _logs.add(id, PluginLogLevel.info, _l10n.shell_pluginLogRestarted);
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
