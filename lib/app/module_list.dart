import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/modules/authenticator/authenticator_module.dart';
import 'package:mosaic/modules/files/files_module.dart';
import 'package:mosaic/modules/home/home_module.dart';
import 'package:mosaic/modules/music/music_module.dart';
import 'package:mosaic/modules/settings/settings_module.dart';
import 'package:mosaic/modules/video/video_module.dart';

/// 编译进 App 的模块清单。**这是唯一 import 各个模块的地方**（ARCHITECTURE.md 第 1 节）。
///
/// 加新模块：在 `modules/<id>/` 下写好模块，再在这里加一行。
/// 这里的顺序就是默认顺序；用户调整过的顺序保存在设置里。
///
/// 视频、验证器现在是占位模块（只有「即将推出」页面），到对应阶段（视频 Phase 5、验证器 Phase 6）再做内容。
/// 首页固定在导航最上面、设置固定在最下面（`navPin`）。
List<AppModule> builtInModules() => [
  const HomeModule(),
  MusicModule(),
  const FilesModule(),
  const VideoModule(),
  const AuthenticatorModule(),
  const SettingsModule(),
];
