import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/app/dev/gallery_page.dart';
import 'package:mosaic/app/shell/module_gate.dart';
import 'package:mosaic/core/module/module_layout.dart';
import 'package:mosaic/core/module/module_registry.dart';

/// 应用路由：由模块清单生成（ARCHITECTURE.md 第 6 节）。
///
/// - 每个模块的页面外面包一层 [ModuleGate]：第一次进入时才初始化模块
/// - 被关掉的模块，它的页面会被重定向到首页；开关变化时自动重新检查
///
/// 现在首页临时放组件预览页。P1-5 会改成 StatefulShellRoute 搭出外壳（侧栏 / Dock），
/// P1-8 换成首页模块。
final routerProvider = Provider<GoRouter>((ref) {
  final registry = ref.watch(moduleRegistryProvider);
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
      GoRoute(path: '/', builder: (context, state) => const GalleryPage()),
      for (final module in registry.modules)
        if (module.routes.isNotEmpty)
          ShellRoute(
            builder: (context, state, child) =>
                ModuleGate(moduleId: module.id, child: child),
            routes: module.routes,
          ),
    ],
  );
  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});
