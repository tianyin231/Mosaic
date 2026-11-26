import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/utils/pinyin.dart';
import 'package:mosaic/modules/files/data/directory_lister.dart';
import 'package:mosaic/modules/files/domain/file_entry.dart';
import 'package:mosaic/modules/files/domain/file_sort.dart';
import 'package:mosaic/modules/files/ui/controllers/files_prefs.dart';

/// 读文件夹的办法：默认在后台 isolate 里读，测试里换成假的
final directoryListerProvider = Provider<DirectoryLister>(
  (ref) => listDirectoryInBackground,
);

/// 一个文件夹的内容（没排序、没过滤）。离开页面就丢掉，回来时重新读（文件夹可能变了）
final directoryProvider = FutureProvider.autoDispose
    .family<DirectoryListing, String>(
      (ref, path) => ref.watch(directoryListerProvider)(path),
      // 读失败（没权限、不存在）是正常结果，不是异常，不用自动重试
      retry: (_, _) => null,
    );

/// 文件夹页的过滤词（每个文件夹一份，离开就清掉）
final folderFilterProvider = NotifierProvider.autoDispose
    .family<FolderFilter, String, String>(FolderFilter.new);

class FolderFilter extends Notifier<String> {
  FolderFilter(this.path);

  final String path;

  @override
  String build() => '';

  void set(String value) => state = value;
}

/// 要显示的内容：按设置藏起隐藏文件、按过滤词（可以用拼音）过滤、排序
final visibleEntriesProvider = Provider.autoDispose
    .family<List<FileEntry>?, String>((ref, path) {
      final listing = ref.watch(directoryProvider(path)).value;
      if (listing == null || listing.error != null) return null;
      final showHidden = ref.watch(
        filesPrefsProvider.select((p) => p.showHidden),
      );
      final sort = ref.watch(filesPrefsProvider.select((p) => p.sort));
      final query = ref.watch(folderFilterProvider(path)).trim().toLowerCase();
      final shown = [
        for (final e in listing.entries)
          if ((showHidden || !e.hidden) &&
              (query.isEmpty || PinyinText.of(e.name).matches(query)))
            e,
      ];
      return sortEntries(shown, sort);
    });
