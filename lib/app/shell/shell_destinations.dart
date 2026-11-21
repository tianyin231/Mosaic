import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/core/module/module_providers.dart';
import 'package:mosaic/core/module/module_registry.dart';
import 'package:mosaic/design/icons/app_icons.dart';

/// 首页分支的 id。首页现在是组件预览页（临时），P1-8 换成首页模块。
const String homeBranchId = 'home';

/// 外壳里各个分支的顺序：首页 + 每个有页面的模块（按登记顺序，**包括被关掉的**）。
///
/// 路由（router.dart）按这个顺序建分支，导航按这个顺序找分支编号，两边必须一致。
final shellBranchIdsProvider = Provider<List<String>>((ref) {
  final registry = ref.watch(moduleRegistryProvider);
  return [
    homeBranchId,
    for (final m in registry.modules)
      if (m.routes.isNotEmpty) m.id,
  ];
});

/// 导航里的一个入口（侧栏的一行、Dock 的一个按钮）。
@immutable
class ShellDestination {
  const ShellDestination({
    required this.id,
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.branchIndex,
    this.pinned = false,
  });

  final String id;
  final String label;
  final IconData icon;
  final IconData selectedIcon;

  /// 对应 StatefulShellRoute 里的第几个分支
  final int branchIndex;

  /// 固定在侧栏最下面（设置）。Dock 里排在最后
  final bool pinned;
}

/// 当前导航里显示的入口：首页 + 打开着的模块（按用户排的顺序），
/// 最后是固定在最下面的模块（设置）。
List<ShellDestination> shellDestinations(BuildContext context, WidgetRef ref) {
  final branchIds = ref.watch(shellBranchIdsProvider);
  final modules = ref.watch(enabledModulesProvider);
  ShellDestination of(AppModule m) => ShellDestination(
    id: m.id,
    label: m.title(context),
    icon: m.icon,
    selectedIcon: m.selectedIcon,
    branchIndex: branchIds.indexOf(m.id),
    pinned: m.pinnedToBottom,
  );
  return [
    const ShellDestination(
      id: homeBranchId,
      label: '首页',
      icon: AppIcons.house,
      selectedIcon: AppIcons.houseFill,
      branchIndex: 0,
    ),
    for (final m in modules)
      if (branchIds.contains(m.id) && !m.pinnedToBottom) of(m),
    for (final m in modules)
      if (branchIds.contains(m.id) && m.pinnedToBottom) of(m),
  ];
}
