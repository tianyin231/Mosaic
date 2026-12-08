import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/modules/authenticator/authenticator_module.dart';
import 'package:mosaic/modules/files/files_module.dart';
import 'package:mosaic/modules/home/home_module.dart';
import 'package:mosaic/modules/music/music_module.dart';
import 'package:mosaic/modules/settings/settings_module.dart';

/// 编译进 App 的模块清单。**这是唯一 import 各个模块的地方**（ARCHITECTURE.md 第 1 节）。
///
/// 加新模块：在 `modules/<id>/` 下写好模块，再在这里加一行。
/// 这里的顺序就是默认顺序；用户调整过的顺序保存在设置里。
///
/// 首页固定在导航最上面、设置固定在最下面（`navPin`）。
///
/// 视频（`video`）到 Phase 5 再加回来。以前放过一个只有「即将推出」的占位页，
/// 手机底栏上占了一格，把常用的「密码」挤进了「更多」，2026-12-08 拿掉了（UI-1）。
/// 加回来时它是「新加的模块」，排在用户已有的顺序后面。
List<AppModule> builtInModules() => [
  const HomeModule(),
  MusicModule(),
  const FilesModule(),
  AuthenticatorModule(),
  const SettingsModule(),
];
