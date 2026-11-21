import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 开发用的页面（比如组件预览）。只在调试版里登记（见 main.dart），设置「关于」里显示入口。
///
/// 这样设置模块不用 import `app/`，也能打开外壳里的开发页面。
@immutable
class DevTool {
  const DevTool({required this.label, required this.builder});

  final String label;
  final WidgetBuilder builder;
}

/// 登记的开发页面。正式版是空的
final devToolsProvider = Provider<List<DevTool>>((ref) => const []);
