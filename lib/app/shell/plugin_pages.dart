import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/app/shell/keep_alive_switcher.dart';
import 'package:mosaic/app/shell/module_gate.dart';
import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/core/module/module_layout.dart';
import 'package:mosaic/core/module/module_registry.dart';

/// 脚本插件的页面：所有脚本插件共用一个外壳分支（ADR-0015），这里自己管每个插件一页。
///
/// 打开过的插件切走后页面保留（和原生插件一样）；被关掉、卸载的直接销毁；换了新版本的重新建。
class PluginPages extends ConsumerStatefulWidget {
  const PluginPages({super.key, required this.state});

  /// 当前路由，`pluginId` 是要显示的插件
  final GoRouterState state;

  static const String idParameter = 'pluginId';

  @override
  ConsumerState<PluginPages> createState() => _PluginPagesState();
}

class _PluginPagesState extends ConsumerState<PluginPages> {
  /// 打开过的插件
  final Set<String> _opened = {};

  @override
  Widget build(BuildContext context) {
    final current = widget.state.pathParameters[PluginPages.idParameter]!;
    _opened.add(current);
    final registry = ref.watch(moduleRegistryProvider);
    final layout = ref.watch(moduleLayoutProvider);
    _opened.removeWhere(
      (id) => registry.byId(id) == null || !layout.isEnabled(id),
    );
    return KeepAliveSwitcher(
      current: current,
      pages: {for (final id in _opened) id: _page(registry.byId(id)!)},
    );
  }

  Widget _page(AppModule module) {
    final route = module.routes.whereType<GoRoute>().firstOrNull;
    return ModuleGate(
      // 换了新版本是另一个模块对象
      key: ObjectKey(module),
      moduleId: module.id,
      child: Builder(
        builder: (context) =>
            route?.builder?.call(context, widget.state) ??
            const SizedBox.expand(),
      ),
    );
  }
}
