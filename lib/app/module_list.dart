import 'package:flutter/foundation.dart';

import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/modules/authenticator/authenticator_module.dart';
import 'package:mosaic/modules/demo/demo_module.dart';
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
/// 音乐、文件、视频、验证器现在是占位模块（只有「即将推出」页面），到对应阶段再做内容。
/// 首页固定在导航最上面、设置固定在最下面（`navPin`）。
///
/// 示例模块（docs/modules/demo.md）只在调试版里有，Phase 2 开始后删除。
/// [includeDemo] 默认跟着「是不是调试版」走，测试里可以指定。
List<AppModule> builtInModules({bool includeDemo = kDebugMode}) => [
  const HomeModule(),
  const MusicModule(),
  const FilesModule(),
  const VideoModule(),
  const AuthenticatorModule(),
  if (includeDemo) const DemoModule(),
  const SettingsModule(),
];
