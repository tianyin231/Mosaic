import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/module/module_providers.dart';
import 'package:mosaic/core/module/module_registry.dart';
import 'package:mosaic/modules/music/data/music_library.dart';
import 'package:mosaic/modules/music/data/music_library_owner.dart';

/// 初始化好的曲库。**只能在模块初始化之后用**（音乐页面在 ModuleGate 后面，没问题；
/// 设置分区不会初始化模块，要用 [MusicSettingsController] 里的办法）。
///
/// 模块关掉再打开时会换成新的曲库（跟着 moduleReadyProvider 重新计算）。
final musicLibraryProvider = Provider<MusicLibrary>((ref) {
  ref.watch(moduleReadyProvider(musicModuleId));
  final lib = _ownerOf(ref)?.library;
  if (lib == null) throw StateError('音乐模块还没有初始化');
  return lib;
});

MusicLibraryOwner? _ownerOf(Ref ref) {
  final m = ref.watch(moduleRegistryProvider).byId(musicModuleId);
  return m is MusicLibraryOwner ? m as MusicLibraryOwner : null;
}

/// 选文件夹，返回系统给的地址（安卓上是 content:// 地址，用 `folderPathFromUri` 转成路径）。
/// 包一层 provider，测试里换成假的（测试环境打不开系统的选择框）
final pickMusicFolderProvider = Provider<Future<Uri?> Function(String title)>(
  (ref) =>
      (title) => FilePicker.pickDirectory(dialogTitle: title),
);

/// 设置分区和曲库页面共用的「曲库设置」。
@immutable
class MusicSettingsState {
  const MusicSettingsState({
    required this.folders,
    required this.autoScan,
    required this.coverBackground,
    this.lastScanMs,
    this.lastScanCount,
  });

  final List<String> folders;
  final bool autoScan;
  final bool coverBackground;
  final int? lastScanMs;
  final int? lastScanCount;
}

/// 曲库文件夹、自动扫描开关、上次扫描结果。
///
/// 存在设置里，**不用初始化模块就能读**（设置页打开时不初始化模块）；
/// 要动曲库（加 / 删文件夹、重新扫描）时才初始化模块。
class MusicSettingsController extends Notifier<MusicSettingsState> {
  @override
  MusicSettingsState build() {
    final lib = _ownerOf(ref)?.library;
    if (lib != null) {
      // 模块已经在运行：扫描结束时刷新「上次扫描」
      void onStatus() {
        if (!lib.status.value.scanning) _reload();
      }

      lib.status.addListener(onStatus);
      ref.onDispose(() => lib.status.removeListener(onStatus));
    }
    return _read();
  }

  MusicSettingsState _read() {
    final s = ref.read(moduleContextProvider(musicModuleId)).settings;
    return MusicSettingsState(
      folders: s.getStringList(MusicSettingKeys.folders) ?? const [],
      autoScan: s.getBool(MusicSettingKeys.autoScan) ?? true,
      coverBackground: s.getBool(MusicSettingKeys.coverBackground) ?? true,
      lastScanMs: s.getInt(MusicSettingKeys.lastScanMs),
      lastScanCount: s.getInt(MusicSettingKeys.lastScanCount),
    );
  }

  void _reload() {
    if (ref.mounted) state = _read();
  }

  Future<MusicLibrary> _library() async {
    await ref.read(moduleRuntimeProvider).ensureInitialized(musicModuleId);
    final lib = _ownerOf(ref)?.library;
    if (lib == null) throw StateError('音乐模块还没有初始化');
    return lib;
  }

  /// 加文件夹并开始扫描。已经在曲库里时返回 false
  Future<bool> addFolder(String path) async {
    final added = await (await _library()).addFolder(path);
    _reload();
    return added;
  }

  Future<void> removeFolder(String path) async {
    await (await _library()).removeFolder(path);
    _reload();
  }

  Future<void> rescan() async {
    final scan = (await _library()).rescan();
    _reload();
    await scan;
    _reload();
  }

  Future<void> setAutoScan(bool value) async {
    await ref
        .read(moduleContextProvider(musicModuleId))
        .settings
        .setBool(MusicSettingKeys.autoScan, value);
    _reload();
  }

  Future<void> setCoverBackground(bool value) async {
    await ref
        .read(moduleContextProvider(musicModuleId))
        .settings
        .setBool(MusicSettingKeys.coverBackground, value);
    _reload();
  }
}

final musicSettingsProvider =
    NotifierProvider.autoDispose<MusicSettingsController, MusicSettingsState>(
      MusicSettingsController.new,
    );
