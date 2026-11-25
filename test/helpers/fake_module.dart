import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/core/module/module_context.dart';
import 'package:mosaic/design/icons/app_icons.dart';

/// 测试用的假模块：记录 init / dispose 被调用了几次，可以让 init 失败。
class FakeModule extends AppModule {
  FakeModule(
    this.id, {
    this.canDisable = true,
    this.enabledByDefault = true,
    this.failInitTimes = 0,
    this.customRoutes,
    this.widgets = const [],
    this.moduleCommands = const [],
    this.searchFor,
  });

  @override
  final String id;

  @override
  final bool canDisable;

  @override
  final bool enabledByDefault;

  /// 前几次 init 抛异常
  int failInitTimes;

  /// 自定义路由；不给时用默认的 `/<id>` 和 `/<id>/detail`
  final List<RouteBase>? customRoutes;

  /// 首页小组件
  final List<HomeWidgetSpec> widgets;

  @override
  List<HomeWidgetSpec> homeWidgets(BuildContext context) => widgets;

  /// 命令面板里的命令
  final List<AppCommand> moduleCommands;

  @override
  List<AppCommand> commands(BuildContext context) => moduleCommands;

  /// 给了就能搜：搜索词 → 结果
  final Future<List<SearchResult>> Function(String query)? searchFor;

  /// 被搜过哪些词
  final List<String> searchedQueries = [];

  @override
  bool get searchable => searchFor != null;

  @override
  Future<List<SearchResult>> search(BuildContext context, String query) {
    searchedQueries.add(query);
    return searchFor!(query);
  }

  int initCount = 0;
  int disposeCount = 0;
  ModuleContext? context;

  @override
  String title(BuildContext context) => '假模块 $id';

  @override
  IconData get icon => AppIcons.squaresFour;

  @override
  List<RouteBase> get routes =>
      customRoutes ??
      [
        GoRoute(
          path: '/$id',
          builder: (context, state) => Text('$id 的页面'),
          routes: [
            GoRoute(
              path: 'detail',
              builder: (context, state) => Text('$id 的详情'),
            ),
          ],
        ),
      ];

  @override
  Future<void> init(ModuleContext context) async {
    initCount++;
    this.context = context;
    if (failInitTimes > 0) {
      failInitTimes--;
      throw Exception('$id 初始化失败（测试故意的）');
    }
  }

  @override
  Future<void> dispose() async => disposeCount++;
}
