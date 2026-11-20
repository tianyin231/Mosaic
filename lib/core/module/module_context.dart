import 'dart:io';

import 'package:logging/logging.dart';

import 'package:mosaic/core/services/settings/settings.dart';

/// 外壳交给模块的「工具箱」。
///
/// 模块的页面和控制器通过 `moduleContextProvider('<id>')` 拿到它。
/// 以后会加上 FileOpener（P3）、CommandBus（P1-9）等。
class ModuleContext {
  const ModuleContext({
    required this.moduleId,
    required this.dataDir,
    required this.settings,
    required this.log,
  });

  final String moduleId;

  /// 模块自己的数据目录：`<应用数据目录>/modules/<id>/`
  final Directory dataDir;

  /// 模块自己的设置：读写时自动加上 `<id>.` 前缀
  final ScopedSettings settings;

  /// 模块自己的日志记录器，名字是 `module.<id>`
  final Logger log;
}
