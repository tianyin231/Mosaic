import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/module/module_providers.dart';
import 'package:mosaic/core/services/settings/settings.dart';
import 'package:mosaic/modules/files/domain/favorite_folders.dart';
import 'package:mosaic/modules/files/domain/file_paths.dart';
import 'package:mosaic/modules/files/domain/file_sort.dart';
import 'package:mosaic/modules/files/domain/recent_files.dart';

const filesModuleId = 'files';

/// 设置里的键（自动带 `files.` 前缀，docs/modules/files.md 第 5 节）
abstract final class FilesSettingKeys {
  static const favorites = 'favorites';
  static const recent = 'recent';
  static const viewMode = 'viewMode';
  static const sort = 'sort';
  static const sortDesc = 'sortDesc';
  static const showHidden = 'showHidden';
}

enum FileViewMode { list, grid }

/// 文件模块的全部设置和用户数据（收藏、最近）。都很小，一起放在一个对象里。
@immutable
class FilesPrefs {
  const FilesPrefs({
    this.favorites = const [],
    this.recent = const [],
    this.viewMode = FileViewMode.list,
    this.sort = FileSort.byName,
    this.showHidden = false,
  });

  final List<FavoriteFolder> favorites;
  final List<RecentFile> recent;
  final FileViewMode viewMode;
  final FileSort sort;
  final bool showHidden;

  bool isFavorite(String path) => favorites.any((f) => f.path == path);

  FilesPrefs copyWith({
    List<FavoriteFolder>? favorites,
    List<RecentFile>? recent,
    FileViewMode? viewMode,
    FileSort? sort,
    bool? showHidden,
  }) => FilesPrefs(
    favorites: favorites ?? this.favorites,
    recent: recent ?? this.recent,
    viewMode: viewMode ?? this.viewMode,
    sort: sort ?? this.sort,
    showHidden: showHidden ?? this.showHidden,
  );
}

/// 现在的时间（UTC 毫秒），测试里换成固定的
final filesNowProvider = Provider<int Function()>(
  (ref) =>
      () => DateTime.now().toUtc().millisecondsSinceEpoch,
);

/// 读写文件模块的设置。**不用初始化模块**（文件模块没有要初始化的东西，首页小组件、设置页也能直接用）。
class FilesPrefsController extends Notifier<FilesPrefs> {
  ScopedSettings get _settings =>
      ref.read(moduleContextProvider(filesModuleId)).settings;

  @override
  FilesPrefs build() {
    final s = ref.watch(moduleContextProvider(filesModuleId)).settings;
    final sortName = s.getString(FilesSettingKeys.sort);
    final view = s.getString(FilesSettingKeys.viewMode);
    return FilesPrefs(
      favorites: FavoriteFolders.decode(
        s.getString(FilesSettingKeys.favorites),
      ),
      recent: RecentFiles.decode(s.getString(FilesSettingKeys.recent)),
      viewMode: FileViewMode.values.asNameMap()[view] ?? FileViewMode.list,
      sort: FileSort(
        FileSortBy.values.asNameMap()[sortName] ?? FileSortBy.name,
        descending: s.getBool(FilesSettingKeys.sortDesc) ?? false,
      ),
      showHidden: s.getBool(FilesSettingKeys.showHidden) ?? false,
    );
  }

  /// 收藏文件夹（名字默认是文件夹名）
  Future<void> addFavorite(String path) => _setFavorites(
    FavoriteFolders.add(
      state.favorites,
      FavoriteFolder(path: path, name: FilePaths.nameOf(path)),
    ),
  );

  Future<void> removeFavorite(String path) =>
      _setFavorites(FavoriteFolders.remove(state.favorites, path));

  Future<void> toggleFavorite(String path) =>
      state.isFavorite(path) ? removeFavorite(path) : addFavorite(path);

  Future<void> moveFavorite(int oldIndex, int newIndex) =>
      _setFavorites(FavoriteFolders.move(state.favorites, oldIndex, newIndex));

  Future<void> _setFavorites(List<FavoriteFolder> list) {
    state = state.copyWith(favorites: list);
    return _settings.setString(
      FilesSettingKeys.favorites,
      FavoriteFolders.encode(list),
    );
  }

  /// 记一笔「刚看过这个文件」
  Future<void> recordOpened(String path) => _setRecent(
    RecentFiles.add(state.recent, path, ref.read(filesNowProvider)()),
  );

  Future<void> removeRecent(String path) =>
      _setRecent(RecentFiles.remove(state.recent, path));

  Future<void> clearRecent() => _setRecent(const []);

  Future<void> _setRecent(List<RecentFile> list) {
    state = state.copyWith(recent: list);
    return _settings.setString(
      FilesSettingKeys.recent,
      RecentFiles.encode(list),
    );
  }

  Future<void> setViewMode(FileViewMode mode) {
    state = state.copyWith(viewMode: mode);
    return _settings.setString(FilesSettingKeys.viewMode, mode.name);
  }

  /// 点同一种排序时切换升降序，换一种时从升序开始（修改时间、大小从新到旧、从大到小更常用）
  Future<void> sortBy(FileSortBy by) {
    final cur = state.sort;
    final next = cur.by == by
        ? cur.copyWith(descending: !cur.descending)
        : FileSort(
            by,
            descending: by == FileSortBy.modified || by == FileSortBy.size,
          );
    state = state.copyWith(sort: next);
    return Future.wait([
      _settings.setString(FilesSettingKeys.sort, next.by.name),
      _settings.setBool(FilesSettingKeys.sortDesc, next.descending),
    ]);
  }

  Future<void> setShowHidden(bool value) {
    state = state.copyWith(showHidden: value);
    return _settings.setBool(FilesSettingKeys.showHidden, value);
  }
}

final filesPrefsProvider = NotifierProvider<FilesPrefsController, FilesPrefs>(
  FilesPrefsController.new,
);
