import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

/// 应用数据目录。启动时解析一次，在 ProviderScope 里覆盖（见 main.dart）。
final appPathsProvider = Provider<AppPaths>(
  (ref) => throw UnimplementedError('appPathsProvider 需要在 ProviderScope 里覆盖'),
);

/// App 存数据的位置（ARCHITECTURE.md 第 7 节）：
///
/// ```
/// <应用数据目录>/
///   shell/            外壳自己的数据（比如背景图）
///   modules/<id>/     每个模块一个目录
///   plugins/<id>/     装好的脚本插件
///   logs/
/// ```
class AppPaths {
  const AppPaths(this.root);

  /// 解析系统给 App 的数据目录（Windows 在 AppData\Roaming 下，安卓在应用私有目录里）。
  static Future<AppPaths> resolve() async =>
      AppPaths(await getApplicationSupportDirectory());

  final Directory root;

  /// 某个模块的数据目录（不保证已经创建）
  Directory moduleDir(String moduleId) =>
      Directory.fromUri(root.uri.resolve('modules/$moduleId/'));

  /// 装好的脚本插件（每个一个文件夹，不保证已经创建）
  Directory get pluginsDir => Directory.fromUri(root.uri.resolve('plugins/'));

  /// 外壳自己的数据目录（不保证已经创建）
  Directory get shellDir => Directory.fromUri(root.uri.resolve('shell/'));
}
