import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/core/module/module_providers.dart';
import 'package:mosaic/core/module/module_registry.dart';

/// 所有脚本插件共用的那个分支（不是模块 id，模块 id 里没有 `*`）
const String scriptBranchId = '*';

/// 外壳里各个分支的顺序：每个有页面的原生插件一个（按登记顺序，**包括被关掉的**），
/// 最后一个是所有脚本插件共用的（[scriptBranchId]）。
///
/// 路由（router.dart）按这个顺序建分支，导航按这个顺序找分支编号，两边必须一致。
/// **App 运行中不能变**：go_router 的分支变了要重建整个路由，所有页面的状态都会丢。
/// 所以脚本插件（会装、会卸）不能各占一个分支（ADR-0015）
final shellBranchIdsProvider = Provider<List<String>>((ref) {
  final registry = ref.watch(moduleRegistryProvider);
  return [
    for (final m in registry.modules)
      if (!_isScript(m) && m.routes.isNotEmpty) m.id,
    scriptBranchId,
  ];
});

bool _isScript(AppModule m) => m.pluginInfo.kind == PluginKind.script;

/// 模块的第一页
String entryPathOf(AppModule module) =>
    module.routes.whereType<GoRoute>().firstOrNull?.path ?? '/${module.id}';

/// 导航里的一个入口（侧栏的一行、Dock 的一个按钮）。
@immutable
class ShellDestination {
  const ShellDestination({
    required this.id,
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.branchIndex,
    this.scriptPath,
    this.pinned = false,
    this.children = const [],
  });

  final String id;
  final String label;
  final IconData icon;
  final IconData selectedIcon;

  /// 对应 StatefulShellRoute 里的第几个分支
  final int branchIndex;

  /// 脚本插件的页面地址；原生插件是 null。脚本插件共用一个分支，光靠 [branchIndex] 分不清是哪一个
  final String? scriptPath;

  /// 固定在侧栏最下面（设置）。Dock 里排在最后
  final bool pinned;

  /// 完整侧栏里显示在下面的子入口（模块的 `navChildren`）
  final List<NavChild> children;
}

/// 导航里模块的顺序：固定在最上面的（首页）→ 打开着的模块（按用户排的顺序）→ 固定在最下面的（设置）。
///
/// 只包含有页面的模块。路由用它决定打开 `/` 时去哪（第一个）。
final navModulesProvider = Provider<List<AppModule>>((ref) {
  final modules = [
    for (final m in ref.watch(enabledModulesProvider))
      if (m.routes.isNotEmpty) m,
  ];
  return [
    for (final pin in const [NavPin.top, NavPin.none, NavPin.bottom])
      for (final m in modules)
        if (m.navPin == pin) m,
  ];
});

/// 当前导航里显示的入口（顺序见 [navModulesProvider]）。
List<ShellDestination> shellDestinations(BuildContext context, WidgetRef ref) {
  final branchIds = ref.watch(shellBranchIdsProvider);
  return [
    for (final m in ref.watch(navModulesProvider))
      ShellDestination(
        id: m.id,
        label: m.title(context),
        icon: m.icon,
        selectedIcon: m.selectedIcon,
        branchIndex: branchIds.indexOf(_isScript(m) ? scriptBranchId : m.id),
        scriptPath: _isScript(m) ? entryPathOf(m) : null,
        pinned: m.navPin == NavPin.bottom,
        children: m.navChildren(context),
      ),
  ];
}
