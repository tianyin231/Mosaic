import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// 快捷键：Windows / Linux / 安卓用 Ctrl，苹果系统用 ⌘。
///
/// 用 [defaultTargetPlatform] 判断，测试里可以切换。
abstract final class AppShortcuts {
  static bool get _apple =>
      defaultTargetPlatform == TargetPlatform.macOS ||
      defaultTargetPlatform == TargetPlatform.iOS;

  /// 主修饰键 + [key]：比如 Ctrl+K / ⌘K；[shift] 为 true 时再加 Shift（Ctrl+Shift+D / ⌘⇧D）
  static SingleActivator primary(
    LogicalKeyboardKey key, {
    bool shift = false,
  }) => SingleActivator(key, control: !_apple, meta: _apple, shift: shift);

  /// 打开命令面板：Ctrl+K / ⌘K
  static SingleActivator get commandPalette => primary(LogicalKeyboardKey.keyK);

  /// 显示给用户看的写法：「Ctrl K」/「⌘K」
  static String label(SingleActivator a) {
    final apple = _apple;
    final parts = <String>[
      if (a.control) apple ? '⌃' : 'Ctrl',
      if (a.meta) apple ? '⌘' : 'Win',
      if (a.alt) apple ? '⌥' : 'Alt',
      if (a.shift) apple ? '⇧' : 'Shift',
      _keyName(a.trigger),
    ];
    return parts.join(apple ? '' : ' ');
  }

  static String _keyName(LogicalKeyboardKey key) => switch (key) {
    LogicalKeyboardKey.comma => ',',
    LogicalKeyboardKey.period => '.',
    LogicalKeyboardKey.slash => '/',
    LogicalKeyboardKey.space => 'Space',
    LogicalKeyboardKey.enter => 'Enter',
    LogicalKeyboardKey.arrowLeft => '←',
    LogicalKeyboardKey.arrowRight => '→',
    LogicalKeyboardKey.arrowUp => '↑',
    LogicalKeyboardKey.arrowDown => '↓',
    _ => key.keyLabel.toUpperCase(),
  };
}
