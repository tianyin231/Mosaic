import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/module/plugin_info.dart';

/// 装、卸脚本插件（P4-3，ADR-0016）。
///
/// 实现在 `app/plugins/`（模块不能 import `app/`），插件管理页通过这个接口用
abstract interface class PluginManager {
  /// 读一个插件、检查，**还不装**：先给用户看是什么、要什么权限。
  /// 不能装时抛 [PluginImportException]
  Future<PluginCandidate> inspect(PluginSource source);

  /// 装上（或者换成新版本）。马上生效，不用重启
  Future<void> install(PluginCandidate candidate);

  /// 卸载。[deleteData] 为 true 时连它存的数据一起删，不能恢复
  Future<void> uninstall(String id, {required bool deleteData});

  /// 删掉一个读不出来的插件（[BrokenPlugin.folder]）
  Future<void> removeBroken(String folder);

  /// 开发模式（P4-5b，电脑上）：插件 [id] 连接到文件夹 [path]，以后里面的文件一改就自动重新装上。
  /// 插件要先装好（一般是刚从这个文件夹 [install] 的）
  Future<void> connect(String id, String path);

  /// 断开连接的文件夹，装好的插件不动
  Future<void> disconnect(String id);

  /// 新建插件（开发模式）：在 [parent] 里建一个叫 [id] 的文件夹，从模板生成，装上并连接。
  /// 返回新文件夹的路径。不能建时抛 [PluginImportException]
  Future<String> create({
    required String parent,
    required String id,
    required String name,
  });
}

/// 启动时在 ProviderScope 里覆盖
final pluginManagerProvider = Provider<PluginManager>(
  (ref) =>
      throw UnimplementedError('pluginManagerProvider 需要在 ProviderScope 里覆盖'),
);

/// 读不出来的脚本插件。启动时覆盖
final brokenPluginsProvider = Provider<List<BrokenPlugin>>((ref) => const []);

/// 开发模式里插件连接的文件夹：插件 id → 文件夹路径。启动时覆盖
final pluginFoldersProvider = Provider<Map<String, String>>((ref) => const {});

/// 插件 id 的写法（`plugin.json` 的 `id`）：小写字母和数字，字母开头
final RegExp pluginIdPattern = RegExp(r'^[a-z][a-z0-9]*$');

/// 从哪里导入
sealed class PluginSource {
  const PluginSource();
}

/// 一个文件夹（电脑上）
class PluginFolder extends PluginSource {
  const PluginFolder(this.path);

  final String path;
}

/// 一个 zip 压缩包的内容
class PluginZip extends PluginSource {
  const PluginZip(this.bytes);

  final Uint8List bytes;

  /// 压缩包最多多大。超过的不读进内存（可能是拿错了文件）
  static const int maxBytes = 2 * 1024 * 1024;
}

/// 不能导入。[message] 是给用户看的
class PluginImportException implements Exception {
  const PluginImportException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 检查过、可以装的插件
@immutable
class PluginCandidate {
  const PluginCandidate({
    required this.id,
    required this.name,
    required this.icon,
    required this.info,
    required this.payload,
    this.description,
    this.installed,
  });

  final String id;
  final String name;
  final String? description;
  final IconData icon;
  final PluginInfo info;

  /// 已经装了同一个 id 的：它的说明；没装过是 null
  final PluginInfo? installed;

  /// 宿主自己用的（插件的内容）
  final Object payload;

  PluginChange get change {
    final old = installed;
    if (old == null) return PluginChange.install;
    final order = comparePluginVersions(info.version, old.version);
    return order > 0
        ? PluginChange.update
        : order < 0
        ? PluginChange.downgrade
        : PluginChange.reinstall;
  }

  /// 这次新要的权限（更新时要特别说明）；第一次装时是全部
  Set<PluginPermission> get newPermissions =>
      info.permissions.difference(installed?.permissions ?? const {});
}

/// 装上以后相当于什么
enum PluginChange {
  /// 第一次装
  install,

  /// 换成更新的版本
  update,

  /// 版本一样，重装
  reinstall,

  /// 换成更旧的版本
  downgrade,
}

/// 比较两个版本号（`数字.数字.数字`）：前面的新是正数，旧是负数，一样是 0
int comparePluginVersions(String a, String b) {
  List<int> parts(String v) => [
    for (final p in v.split('.')) int.tryParse(p) ?? 0,
  ];
  final x = parts(a);
  final y = parts(b);
  for (var i = 0; i < x.length || i < y.length; i++) {
    final order = (i < x.length ? x[i] : 0).compareTo(i < y.length ? y[i] : 0);
    if (order != 0) return order;
  }
  return 0;
}

/// 读不出来的脚本插件
@immutable
class BrokenPlugin {
  const BrokenPlugin({required this.folder, required this.reason});

  /// 文件夹名（一般就是插件 id）
  final String folder;

  /// 为什么读不出来，给用户看的
  final String reason;
}
