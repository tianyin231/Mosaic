/// 文件模块的地址（docs/modules/files.md 第 3 节）。
library;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

/// 两个「视图」：位置、最近。是同一个页面，切换时只换内容
enum FilesView {
  places('places'),
  recent('recent');

  const FilesView(this.path);

  final String path;

  String get location => '/files/$path';
}

/// 文件夹页。[view] 是从哪个视图进来的（返回时回到它）
String folderLocation(String path, {FilesView view = FilesView.places}) =>
    '${view.location}/open?path=${Uri.encodeQueryComponent(path)}';

/// 文件预览页
String fileLocation(String path, {FilesView view = FilesView.places}) =>
    '${view.location}/view?path=${Uri.encodeQueryComponent(path)}';

/// 当前在哪个视图下面（文件夹页、预览页也属于某个视图）
FilesView currentFilesView(BuildContext context) {
  final segs = GoRouterState.of(context).uri.pathSegments;
  return segs.length > 1 && segs[1] == FilesView.recent.path
      ? FilesView.recent
      : FilesView.places;
}

/// 推入一页（文件夹 → 子文件夹、文件夹 → 预览），返回回到原来那一页
void pushFilesPage(BuildContext context, String location) =>
    unawaited(context.push(location));
