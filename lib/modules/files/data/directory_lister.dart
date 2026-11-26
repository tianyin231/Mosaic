import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';

import 'package:mosaic/modules/files/domain/file_entry.dart';
import 'package:mosaic/modules/files/domain/file_paths.dart';

/// 打不开文件夹的原因（界面按它给提示）
enum DirectoryError { notFound, denied, other }

/// 读一个文件夹的结果：成功时 [entries] 是里面的东西（没排序），失败时 [error] 不为 null。
@immutable
class DirectoryListing {
  const DirectoryListing(this.path, this.entries) : error = null;
  const DirectoryListing.failed(this.path, DirectoryError this.error)
    : entries = const [];

  final String path;
  final List<FileEntry> entries;
  final DirectoryError? error;
}

/// 读文件夹（P3-3）。界面通过 provider 拿到它，测试里换成假的。
typedef DirectoryLister = Future<DirectoryListing> Function(String path);

/// 在后台 isolate 里读：一万个文件也不卡界面（每一项都要读大小和修改时间）
Future<DirectoryListing> listDirectoryInBackground(String path) =>
    Isolate.run(() => listDirectorySync(path));

/// 真正读的地方（同步，放在后台 isolate 里跑）。某一项读不到大小、时间时照样列出来
DirectoryListing listDirectorySync(String path) {
  final List<FileSystemEntity> items;
  try {
    items = Directory(path).listSync(followLinks: false);
  } on FileSystemException catch (e) {
    return DirectoryListing.failed(path, errorOf(e));
  }
  final entries = <FileEntry>[];
  for (final item in items) {
    final name = FilePaths.nameOf(item.path);
    try {
      // stat 会跟着快捷方式（符号链接）走，拿到的是目标的类型
      final st = item.statSync();
      if (st.type == FileSystemEntityType.notFound) continue;
      final isDir = st.type == FileSystemEntityType.directory;
      entries.add(
        FileEntry(
          name: name,
          path: item.path,
          isDir: isDir,
          size: isDir ? 0 : st.size,
          modifiedMs: st.modified.toUtc().millisecondsSinceEpoch,
        ),
      );
    } on FileSystemException {
      entries.add(
        FileEntry(name: name, path: item.path, isDir: item is Directory),
      );
    }
  }
  return DirectoryListing(path, entries);
}

/// 系统错误码：2、3 是找不到（Windows 的 ERROR_FILE/PATH_NOT_FOUND，Linux/安卓的 ENOENT 是 2），
/// 5 是 Windows 的拒绝访问，13 是 Linux/安卓的 EACCES，1 是 EPERM
@visibleForTesting
DirectoryError errorOf(FileSystemException e) => switch (e.osError?.errorCode) {
  2 || 3 => DirectoryError.notFound,
  1 || 5 || 13 => DirectoryError.denied,
  _ => DirectoryError.other,
};
