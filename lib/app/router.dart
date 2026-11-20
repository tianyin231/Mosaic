import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/app/dev/gallery_page.dart';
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
/// - 被关掉的模块，它的页面会被重定向到首页；开关变化时自动重新检查
///
/// 首页现在临时放组件预览页，P1-8 换成首页模块。
final routerProvider = Provider<GoRouter>((ref) {
  final registry = ref.watch(moduleRegistryProvider);
  final branchIds = ref.watch(shellBranchIdsProvider);
  final refresh = ValueNotifier<int>(0);
  ref.listen(moduleLayoutProvider, (previous, next) => refresh.value++);

  final router = GoRouter(
    refreshListenable: refresh,
    redirect: (context, state) {
      final module = registry.moduleForPath(state.uri.path);
      if (module == null) return null;
      return ref.read(moduleLayoutProvider).isEnabled(module.id) ? null : '/';
    },
    routes: <RouteBase>[
      StatefulShellRoute(
        builder: (context, state, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        navigatorContainerBuilder: (context, navigationShell, children) =>
            BranchSwitcher(
              currentIndex: navigationShell.currentIndex,
              children: children,
            ),
        branches: [
          for (final id in branchIds)
            if (id == homeBranchId)
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/',
                    builder: (context, state) => const GalleryPage(),
                  ),
                ],
              )
            else
              _moduleBranch(registry.byId(id)!),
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

/// 一个模块的分支：模块的全部页面外面包一层 ModuleGate。
StatefulShellBranch _moduleBranch(AppModule module) {
  final routes = module.routes;
  final first = routes.whereType<GoRoute>().firstOrNull;
  return StatefulShellBranch(
    initialLocation: first?.path ?? '/${module.id}',
    routes: [
      ShellRoute(
        builder: (context, state, child) =>
            ModuleGate(moduleId: module.id, child: child),
        routes: routes,
      ),
    ],
  );
}
