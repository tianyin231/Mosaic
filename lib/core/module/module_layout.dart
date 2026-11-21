import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/module/module_registry.dart';
import 'package:mosaic/core/services/settings/settings.dart';

/// 用户对模块的安排：顺序，以及哪些被关掉了。
@immutable
class ModuleLayout {
  ModuleLayout({required List<String> order, required Set<String> disabled})
    : order = List.unmodifiable(order),
      disabled = Set.unmodifiable(disabled);

  /// 根据保存的设置恢复。
  ///
  /// - 保存的顺序里已经不存在的模块（比如以后删掉了）会被忽略
  /// - 新加的模块（保存的顺序里没有）排到最后，开关状态取它的 [AppModule.enabledByDefault]
  /// - 不能关的模块（核心模块）永远是打开的
  factory ModuleLayout.restore(
    ModuleRegistry registry, {
    List<String>? savedOrder,
    List<String>? savedDisabled,
  }) {
    final ids = [for (final m in registry.modules) m.id];
    final known = LinkedHashSet<String>.of(
      (savedOrder ?? const <String>[]).where(ids.contains),
    );
    final order = [...known, ...ids.where((id) => !known.contains(id))];
    final saved = (savedDisabled ?? const <String>[]).toSet();
    final disabled = {
      for (final m in registry.modules)
        if (m.canDisable &&
            (known.contains(m.id) ? saved.contains(m.id) : !m.enabledByDefault))
          m.id,
    };
    return ModuleLayout(order: order, disabled: disabled);
  }

  /// 全部模块的顺序（包括被关掉的）
  final List<String> order;

  /// 被关掉的模块
  final Set<String> disabled;

  bool isEnabled(String id) => !disabled.contains(id);

  /// 打开着的模块，按用户排的顺序
  List<String> get enabledOrder => [
    for (final id in order)
      if (isEnabled(id)) id,
  ];

  @override
  bool operator ==(Object other) =>
      other is ModuleLayout &&
      listEquals(other.order, order) &&
      setEquals(other.disabled, disabled);

  @override
  int get hashCode => Object.hash(Object.hashAll(order), disabled.length);
}

/// 模块的开关和顺序，改了马上保存（存在设置的 `shell` 命名空间里）。
final moduleLayoutProvider =
    NotifierProvider<ModuleLayoutController, ModuleLayout>(
      ModuleLayoutController.new,
    );

class ModuleLayoutController extends Notifier<ModuleLayout> {
  /// 设置键：`shell.moduleOrder`、`shell.disabledModules`
  static const String orderKey = 'moduleOrder';
  static const String disabledKey = 'disabledModules';

  ScopedSettings get _settings =>
      ref.read(settingsServiceProvider).scope('shell');

  @override
  ModuleLayout build() {
    final registry = ref.watch(moduleRegistryProvider);
    final settings = ref.watch(settingsServiceProvider).scope('shell');
    return ModuleLayout.restore(
      registry,
      savedOrder: settings.getStringList(orderKey),
      savedDisabled: settings.getStringList(disabledKey),
    );
  }

  /// 打开或关掉一个模块。核心模块（canDisable 为 false）不能关，会抛出 [StateError]。
  Future<void> setEnabled(String id, bool enabled) async {
    final module = ref.read(moduleRegistryProvider).byId(id);
    if (module == null) throw ArgumentError.value(id, 'id', '没有这个模块');
    if (!enabled && !module.canDisable) {
      throw StateError('模块「$id」是核心模块，不能关闭');
    }
    if (state.isEnabled(id) == enabled) return;
    state = ModuleLayout(
      order: state.order,
      disabled: enabled
          ? (state.disabled.toSet()..remove(id))
          : {...state.disabled, id},
    );
    await _save();
  }

  /// 把模块移到第 [toIndex] 位（从 0 开始，指的是移动之后的位置）。
  Future<void> move(String id, int toIndex) async {
    final order = state.order.toList();
    if (!order.remove(id)) throw ArgumentError.value(id, 'id', '没有这个模块');
    order.insert(toIndex.clamp(0, order.length), id);
    state = ModuleLayout(order: order, disabled: state.disabled);
    await _save();
  }

  /// 整体换一个顺序（设置页拖动排序后用）。[order] 必须正好是全部模块，不能多也不能少。
  Future<void> setOrder(List<String> order) async {
    if (order.length != state.order.length ||
        !setEquals(order.toSet(), state.order.toSet())) {
      throw ArgumentError.value(order, 'order', '必须正好包含全部模块');
    }
    state = ModuleLayout(order: order, disabled: state.disabled);
    await _save();
  }

  /// 恢复默认：清掉保存的设置，回到模块登记的顺序和默认开关。
  Future<void> reset() async {
    await _settings.remove(orderKey);
    await _settings.remove(disabledKey);
    state = ModuleLayout.restore(ref.read(moduleRegistryProvider));
  }

  Future<void> _save() async {
    await _settings.setStringList(orderKey, state.order);
    await _settings.setStringList(disabledKey, state.disabled.toList()..sort());
  }
}
