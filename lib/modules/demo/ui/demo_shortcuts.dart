import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'package:mosaic/core/platform/shortcuts.dart';

/// 示例模块的快捷键（命令和页面上的说明共用）
abstract final class DemoShortcuts {
  /// 计数加一：Ctrl+Shift+D / ⌘⇧D
  static SingleActivator get increment =>
      AppShortcuts.primary(LogicalKeyboardKey.keyD, shift: true);
}
