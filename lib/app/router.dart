import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/app/shell/app_shell.dart';
import 'package:mosaic/app/shell/branch_switcher.dart';
import 'package:mosaic/app/shell/module_gate.dart';
import 'package:mosaic/app/shell/shell_destinations.dart';
import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/core/module/module_layout.dart';
import 'package:mosaic/core/module/module_registry.dart';

/// 应用路由：由模块清单生成（ARCHITECTURE.md 第 6 节）。
///
/// - 外壳用 StatefulShellRoute：首页和每个模块各是一个分支，切走再切回来页面状态不丢
/// - 每个模块的页面外面包一层 [ModuleGate]：第一次进入时才初始化模块
/// - 打开 `/`、或者模块被关掉时，去导航里的第一个模块（一般是首页）；开关变化时自动重新检查
final routerProvider = Provider<GoRouter>((ref) {
  final registry = ref.watch(moduleRegistryProvider);
  final branchIds = ref.watch(shellBranchIdsProvider);
  final refresh = ValueNotifier<int>(0);
  ref.listen(moduleLayoutProvider, (previous, next) => refresh.value++);

  final router = GoRouter(
    refreshListenable: refresh,
    redirect: (context, state) {
      final path = state.uri.path;
      final module = registry.moduleForPath(path);
      final reachable =
          module != null && ref.read(moduleLayoutProvider).isEnabled(module.id);
      if (reachable) return null;
      // `/`、被关掉的模块、不认识的地址：去导航里的第一个模块
      final first = ref.read(navModulesProvider).firstOrNull;
      if (first == null) return null;
      final target = _entryPath(first);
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
          for (final id in branchIds) _moduleBranch(registry.byId(id)!),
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

/// 模块的第一页
String _entryPath(AppModule module) =>
    module.routes.whereType<GoRoute>().firstOrNull?.path ?? '/${module.id}';

/// 一个模块的分支：模块的全部页面外面包一层 ModuleGate。
StatefulShellBranch _moduleBranch(AppModule module) {
  final routes = module.routes;
  return StatefulShellBranch(
    initialLocation: _entryPath(module),
    routes: [
      ShellRoute(
        builder: (context, state, child) =>
            ModuleGate(moduleId: module.id, child: child),
        routes: routes,
      ),
    ],
  );
}
