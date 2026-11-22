import 'package:mosaic/modules/music/data/music_library.dart';

/// 音乐模块的 id（定下来就不改）
const musicModuleId = 'music';

/// 持有曲库的东西（就是 MusicModule）。页面和控制器通过它拿到初始化时打开的曲库，
/// 这样 data / ui 不用 import 模块入口文件。
abstract interface class MusicLibraryOwner {
  /// 模块初始化之后才有；关掉模块后又变回 null
  MusicLibrary? get library;
}
