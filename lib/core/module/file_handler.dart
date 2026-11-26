import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/module/module_providers.dart';

/// 文件处理器（P3-5，「用…打开」，ARCHITECTURE.md 第 5 节）：一个模块说「这几种文件我能打开」。
///
/// 文件模块里点一个文件时，先找能打开它的处理器（优先级高的先），比如音频交给音乐模块播放；
/// 右键菜单「用…打开」列出所有能打开它的。模块之间不用互相 import。
@immutable
class FileHandler {
  const FileHandler({
    required this.id,
    required this.label,
    required this.icon,
    required this.extensions,
    required this.open,
    this.priority = 0,
  });

  /// 全局唯一，写成 `<模块id>.<名字>`，比如 `music.play`
  final String id;

  /// 菜单里的名字（「用音乐播放」）
  final String Function(BuildContext context) label;

  final IconData icon;

  /// 能打开的扩展名（小写、不带点）；`*` 表示什么都能打开（文件模块自己的预览）
  final Set<String> extensions;

  /// 越大越优先（默认 0；文件模块的预览是最低的兜底）
  final int priority;

  /// 打开。模块要初始化的话自己做（比如音乐模块先初始化再播放）
  final Future<void> Function(BuildContext context, String path) open;

  bool canOpen(String path) =>
      extensions.contains('*') || extensions.contains(fileExtensionOf(path));
}

/// 扩展名（小写、不带点）；没有时是空字符串
String fileExtensionOf(String path) {
  final slash = path.lastIndexOf(RegExp(r'[\\/]'));
  final name = path.substring(slash + 1);
  final dot = name.lastIndexOf('.');
  if (dot <= 0 || dot == name.length - 1) return '';
  return name.substring(dot + 1).toLowerCase();
}

/// 打开着的模块提供的全部文件处理器
final fileHandlersProvider = Provider<List<FileHandler>>(
  (ref) => [
    for (final m in ref.watch(enabledModulesProvider)) ...m.fileHandlers,
  ],
);

/// 能打开 [path] 的处理器，优先级高的在前（同样优先级按模块在导航里的顺序）
List<FileHandler> handlersFor(List<FileHandler> all, String path) {
  final list = [
    for (final h in all)
      if (h.canOpen(path)) h,
  ];
  // List.sort 不保证稳定，带上原来的位置
  final index = {for (var i = 0; i < list.length; i++) list[i]: i};
  list.sort((a, b) {
    final p = b.priority.compareTo(a.priority);
    return p != 0 ? p : index[a]!.compareTo(index[b]!);
  });
  return list;
}
