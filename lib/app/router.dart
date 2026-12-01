import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/plugins/plugin_toast.dart';
import 'package:mosaic/app/shell/app_shell.dart';
import 'package:mosaic/app/shell/branch_switcher.dart';
import 'package:mosaic/app/shell/module_gate.dart';
import 'package:mosaic/app/shell/plugin_pages.dart';
import 'package:mosaic/app/shell/shell_destinations.dart';
import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/core/module/module_layout.dart';
import 'package:mosaic/core/module/module_registry.dart';

/// 应用路由：由模块清单生成（ARCHITECTURE.md 第 6 节）。
///
/// - 外壳用 StatefulShellRoute：首页和每个模块各是一个分支，切走再切回来页面状态不丢
/// - 每个模块的页面外面包一层 [ModuleGate]：第一次进入时才初始化模块
/// - 打开 `/`、或者模块被关掉、插件被卸载时，去导航里的第一个模块（一般是首页）；变化时自动重新检查
///
/// **App 运行中只建一次**：重建会丢掉所有页面的状态。脚本插件会装、会卸，所以它们共用最后一个分支
/// `/:pluginId`（[PluginPages]，ADR-0015），这里不 watch 会变的东西
final routerProvider = Provider<GoRouter>((ref) {
  final registry = ref.read(moduleRegistryProvider);
  final branchIds = ref.read(shellBranchIdsProvider);
  final refresh = ValueNotifier<int>(0);
  ref
    ..listen(moduleLayoutProvider, (previous, next) => refresh.value++)
    ..listen(moduleRegistryProvider, (previous, next) => refresh.value++);

  final router = GoRouter(
    navigatorKey: ref.watch(rootNavigatorKeyProvider),
    refreshListenable: refresh,
    redirect: (context, state) {
      final path = state.uri.path;
      final module = ref.read(moduleRegistryProvider).moduleForPath(path);
      final reachable =
          module != null && ref.read(moduleLayoutProvider).isEnabled(module.id);
      if (reachable) return null;
      // `/`、被关掉的模块、不认识的地址：去导航里的第一个模块
      final first = ref.read(navModulesProvider).firstOrNull;
      if (first == null) return null;
      final target = entryPathOf(first);
      return target == path ? null : target;
    },
    routes: <RouteBase>[
      StatefulShellRoute(
        builder: (context, state, navigationShell) => AppShell(
          navigationShell: navigationShell,
          location: state.uri.path,
        ),
        navigatorContainerBuilder: (context, navigationShell, children) =>
            BranchSwitcher(
              currentIndex: navigationShell.currentIndex,
              children: children,
            ),
        branches: [
          for (final id in branchIds)
            id == scriptBranchId
                ? _scriptBranch()
                : _moduleBranch(registry.byId(id)!),
        ],
      ),
    ],
  );
  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});

/// 所有脚本插件的分支。要排在最后：`/:pluginId` 什么都能匹配，原生插件的地址要先匹配上。
/// 打开哪个插件由地址决定，外壳不会用 goBranch 进这个分支（见 AppShell）
StatefulShellBranch _scriptBranch() => StatefulShellBranch(
  initialLocation: '/$scriptBranchId',
  routes: [
    GoRoute(
      path: '/:${PluginPages.idParameter}',
      // 固定的 key：换插件时是同一页，里面自己切换，不会有推入动画
      pageBuilder: (context, state) => MaterialPage(
        key: const ValueKey('plugins'),
        child: PluginPages(state: state),
      ),
    ),
  ],
);

/// 一个模块的分支：模块的全部页面外面包一层 ModuleGate。
StatefulShellBranch _moduleBranch(AppModule module) {
  final routes = module.routes;
  return StatefulShellBranch(
    initialLocation: entryPathOf(module),
    routes: [
      ShellRoute(
        builder: (context, state, child) =>
            ModuleGate(moduleId: module.id, child: child),
        routes: routes,
      ),
    ],
  );
}
