import 'package:go_router/go_router.dart';

import 'package:mosaic/app/placeholder_page.dart';

/// 应用路由。
///
/// Phase 0 只有一个占位页。P1-4 / P1-5 会改成由模块注册表生成路由，
/// 并用 StatefulShellRoute 搭出外壳（见 ARCHITECTURE.md 第 6 节）。
final GoRouter appRouter = GoRouter(
  routes: <RouteBase>[
    GoRoute(path: '/', builder: (context, state) => const PlaceholderPage()),
  ],
);
