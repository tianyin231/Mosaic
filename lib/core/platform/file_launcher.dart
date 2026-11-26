import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/log/log.dart';
import 'package:mosaic/core/platform/platform_info.dart';

final _log = appLogger('core.fileLauncher');

/// 交给系统处理文件（P3-3）：在资源管理器里显示、用默认应用打开。只有电脑系统支持，
/// 手机上 [supported] 是 false，界面不显示这两项（安卓「用其他应用打开」以后再做）。
abstract interface class FileLauncher {
  bool get supported;

  /// 打开所在的文件夹并选中它
  Future<bool> reveal(String path);

  /// 用系统默认的应用打开（文件夹就是在资源管理器里打开）
  Future<bool> openDefault(String path);
}

final fileLauncherProvider = Provider<FileLauncher>(
  (ref) => const SystemFileLauncher(),
);

class SystemFileLauncher implements FileLauncher {
  const SystemFileLauncher();

  @override
  bool get supported => PlatformInfo.isDesktop;

  @override
  Future<bool> reveal(String path) {
    if (PlatformInfo.isWindows) {
      // 「/select,」后面跟一个空格再接路径，路径里有空格时 Dart 会给它加引号，explorer 认得
      return _start('explorer.exe', ['/select,', path]);
    }
    if (PlatformInfo.isMacOS) return _start('open', ['-R', path]);
    if (PlatformInfo.isLinux) {
      return _start('xdg-open', [File(path).parent.path]);
    }
    return Future.value(false);
  }

  @override
  Future<bool> openDefault(String path) {
    if (PlatformInfo.isWindows) return _start('explorer.exe', [path]);
    if (PlatformInfo.isMacOS) return _start('open', [path]);
    if (PlatformInfo.isLinux) return _start('xdg-open', [path]);
    return Future.value(false);
  }

  /// 不等它结束（explorer 的退出码总是 1，没有参考价值），能启动就算成功
  static Future<bool> _start(String exe, List<String> args) async {
    try {
      await Process.start(exe, args, mode: ProcessStartMode.detached);
      return true;
    } on ProcessException catch (e) {
      _log.warning('启动 $exe 失败', e);
      return false;
    }
  }
}
