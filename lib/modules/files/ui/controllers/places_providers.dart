import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/platform/file_places.dart';
import 'package:mosaic/core/platform/storage_access.dart';
import 'package:mosaic/modules/files/domain/file_entry.dart';
import 'package:mosaic/modules/files/domain/file_paths.dart';
import 'package:mosaic/modules/files/ui/controllers/files_prefs.dart';

/// 「位置」页上的常用文件夹和磁盘
final placesProvider =
    FutureProvider.autoDispose<
      ({List<FilePlace> folders, List<FilePlace> roots})
    >((ref) async {
      final places = ref.watch(filePlacesProvider);
      final (folders, roots) = await (places.folders(), places.roots()).wait;
      return (folders: folders, roots: roots);
    }, retry: (_, _) => null);

/// 安卓的「所有文件访问权限」现在开没开（从系统设置回来时页面会重新问）
final storageAccessStatusProvider = FutureProvider.autoDispose<StorageAccess>(
  (ref) => ref.watch(storageAccessProvider).status(),
  retry: (_, _) => null,
);

/// 最近文件里哪些还在（不在的显示成灰色）
final recentExistsProvider = FutureProvider.autoDispose<Set<String>>((
  ref,
) async {
  final recent = ref.watch(filesPrefsProvider.select((p) => p.recent));
  final exists = await Future.wait([
    for (final r in recent) File(r.path).exists(),
  ]);
  return {
    for (var i = 0; i < recent.length; i++)
      if (exists[i]) recent[i].path,
  };
}, retry: (_, _) => null);

/// 一个文件的信息（预览页用）；找不到时是 null
final fileInfoProvider = FutureProvider.autoDispose.family<FileEntry?, String>((
  ref,
  path,
) async {
  final st = await FileStat.stat(path);
  if (st.type == FileSystemEntityType.notFound) return null;
  final isDir = st.type == FileSystemEntityType.directory;
  return FileEntry(
    name: FilePaths.nameOf(path),
    path: path,
    isDir: isDir,
    size: isDir ? 0 : st.size,
    modifiedMs: st.modified.toUtc().millisecondsSinceEpoch,
  );
}, retry: (_, _) => null);
