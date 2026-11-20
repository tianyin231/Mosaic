import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/modules/authenticator/authenticator_module.dart';
import 'package:mosaic/modules/files/files_module.dart';
import 'package:mosaic/modules/music/music_module.dart';
import 'package:mosaic/modules/video/video_module.dart';

/// 编译进 App 的模块清单。**这是唯一 import 各个模块的地方**（ARCHITECTURE.md 第 1 节）。
///
/// 加新模块：在 `modules/<id>/` 下写好模块，再在这里加一行。
/// 这里的顺序就是默认顺序；用户调整过的顺序保存在设置里。
///
/// 现在的四个都是占位模块（只有「即将推出」页面），到对应阶段再做内容。
/// 首页（P1-8）、设置（P1-7）、示例模块（P1-10）会陆续加进来。
List<AppModule> builtInModules() => const <AppModule>[
  MusicModule(),
  FilesModule(),
  VideoModule(),
  AuthenticatorModule(),
];
