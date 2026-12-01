import 'package:flutter/foundation.dart';

import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/core/module/module_context.dart';
import 'package:mosaic/core/module/module_registry.dart';

/// 负责模块的懒初始化和释放。
///
/// 生命周期（ARCHITECTURE.md 第 4 节）：已注册 → 已启用 → 已初始化。
/// 模块第一次真正被用到时才调用它的 init()；同时多次请求只会初始化一次；
/// 初始化失败可以重试；模块被关掉时调用 dispose()。
class ModuleRuntime {
  ModuleRuntime({
    required ModuleRegistry Function() registry,
    required this.contextFor,
  }) : _registry = registry; // ignore: prefer_initializing_formals

  /// 每次用到时再取：装、卸脚本插件后注册表会换新的，运行时不重建（不然正在跑的模块会全部停掉）
  final ModuleRegistry Function() _registry;

  /// 取某个模块的 ModuleContext
  final ModuleContext Function(String moduleId) contextFor;

  final Map<String, Future<void>> _initializing = {};
  final Set<String> _ready = {};

  /// 初始化的是哪个模块对象。释放时用它：那时注册表里可能已经换成新版本、或者没有了
  final Map<String, AppModule> _modules = {};

  /// 初始化好、或者被释放时通知（外壳据此显示 / 去掉模块的挂件，见 `moduleIsReadyProvider`）
  final ValueNotifier<int> changes = ValueNotifier(0);

  /// 是否已经初始化完成
  bool isReady(String id) => _ready.contains(id);

  /// 确保模块已经初始化。已经在初始化的，返回同一个 Future。
  Future<void> ensureInitialized(String id) =>
      _initializing[id] ??= _initialize(id);

  Future<void> _initialize(String id) async {
    final module = _registry().byId(id);
    if (module == null) throw ArgumentError.value(id, 'id', '没有这个模块');
    _modules[id] = module;
    final context = contextFor(id);
    try {
      // 同步创建：只是建一个目录，很快；也让测试里不需要真正的异步文件操作
      context.dataDir.createSync(recursive: true);
      await module.init(context);
      _ready.add(id);
      changes.value++;
      context.log.info('初始化完成');
    } catch (e, s) {
      // 去掉失败的记录，下次请求时重新初始化（removeWhere 不返回被删掉的 Future，不会被误当成没 await）
      _initializing.removeWhere((key, _) => key == id);
      _modules.remove(id);
      context.log.severe('初始化失败', e, s);
      rethrow;
    }
  }

  /// 释放模块（模块被关掉时）。没初始化过的模块什么也不做。
  Future<void> disposeModule(String id) async {
    final pending = _initializing.remove(id);
    if (pending == null) return;
    try {
      await pending;
    } on Object {
      // 初始化本来就失败了（已经记过日志），没有需要释放的东西
      return;
    }
    _ready.remove(id);
    changes.value++;
    final module = _modules.remove(id);
    if (module == null) return;
    try {
      await module.dispose();
    } catch (e, s) {
      contextFor(id).log.warning('释放时出错', e, s);
    }
  }

  /// 释放全部模块（App 退出时）。
  Future<void> disposeAll() async {
    for (final id in _initializing.keys.toList()) {
      await disposeModule(id);
    }
  }
}
