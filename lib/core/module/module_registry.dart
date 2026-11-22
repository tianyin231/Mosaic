import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/core/module/app_module.dart';

/// 编译进 App 的全部模块。启动时在 ProviderScope 里用 `app/module_list.dart` 的清单覆盖。
final moduleRegistryProvider = Provider<ModuleRegistry>(
  (ref) =>
      throw UnimplementedError('moduleRegistryProvider 需要在 ProviderScope 里覆盖'),
);

/// 编译进 App 的全部模块（不管有没有被用户关掉）。
///
/// 创建时检查模块清单有没有写错：id 重复、id 格式不对、路由路径不在自己的前缀下……
/// 写错了直接报错，开发时第一次运行就能发现。
class ModuleRegistry {
  ModuleRegistry(List<AppModule> modules)
    : modules = List.unmodifiable(modules) {
    final seen = <String>{};
    for (final m in modules) {
      if (!_idPattern.hasMatch(m.id)) {
        throw ArgumentError('模块 id「${m.id}」不对：只能用小写字母和数字，字母开头');
      }
      if (reservedIds.contains(m.id)) {
        throw ArgumentError('模块 id「${m.id}」是外壳保留的，换一个');
      }
      if (!seen.add(m.id)) {
        throw ArgumentError('模块 id「${m.id}」重复了');
      }
      for (final route in m.routes) {
        if (route is GoRoute && !_belongsTo(route.path, m.id)) {
          throw ArgumentError(
            '模块「${m.id}」的路由「${route.path}」必须是 /${m.id} 或以 /${m.id}/ 开头',
          );
        }
      }
    }
  }

  /// 外壳自己用的名字，不能当模块 id
  /// 外壳和各层自己用的名字：设置命名空间、文案 key 前缀（common_ / shell_ / design_）会撞上
  static const Set<String> reservedIds = {
    'shell',
    'app',
    'core',
    'design',
    'common',
    'l10n',
  };

  static final RegExp _idPattern = RegExp(r'^[a-z][a-z0-9]*$');

  /// 按登记顺序排列的全部模块
  final List<AppModule> modules;

  AppModule? byId(String id) {
    for (final m in modules) {
      if (m.id == id) return m;
    }
    return null;
  }

  /// 某个路由路径属于哪个模块（比如 `/music/album/1` → music），不属于任何模块时返回 null
  AppModule? moduleForPath(String path) {
    for (final m in modules) {
      if (_belongsTo(path, m.id)) return m;
    }
    return null;
  }

  static bool _belongsTo(String path, String id) =>
      path == '/$id' || path.startsWith('/$id/');
}
