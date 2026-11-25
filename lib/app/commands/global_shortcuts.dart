import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/commands/command_palette.dart';
import 'package:mosaic/app/commands/commands.dart';
import 'package:mosaic/app/router.dart';
import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/core/platform/shortcuts.dart';

/// 整个 App 都能用的快捷键：Ctrl+K（⌘K）打开命令面板，以及每条命令自己的快捷键（比如 Ctrl+, 打开设置）。
///
/// 命令的快捷键在输入框里、或命令说现在不生效时会让开（[AppCommand.shortcutInTextField]、[AppCommand.shortcutEnabled]）。
/// 也负责处理 [OpenCommandPaletteIntent]：模块里的搜索按钮发出这个意图就能打开命令面板。
/// 放在 MaterialApp.builder 里，包住整个导航栈。
class GlobalShortcuts extends ConsumerWidget {
  const GlobalShortcuts({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    // 最外层导航栈下面的 context：命令要用它跳转页面、弹出面板
    BuildContext? navigatorContext() =>
        router.routerDelegate.navigatorKey.currentContext;

    final shortcuts = <ShortcutActivator, Intent>{
      AppShortcuts.commandPalette: const OpenCommandPaletteIntent(),
      for (final c in collectCommands(context, ref))
        if (c.shortcut != null) c.shortcut!: _CommandIntent(c),
    };

    return Shortcuts(
      shortcuts: shortcuts,
      child: Actions(
        actions: {
          OpenCommandPaletteIntent: CallbackAction<OpenCommandPaletteIntent>(
            onInvoke: (_) {
              final target = navigatorContext();
              if (target != null) showCommandPalette(target);
              return null;
            },
          ),
          _CommandIntent: _CommandAction(navigatorContext),
        },
        // 保证一开始就有焦点，快捷键才收得到
        child: Focus(autofocus: true, child: child),
      ),
    );
  }
}

class _CommandIntent extends Intent {
  const _CommandIntent(this.command);

  final AppCommand command;
}

/// 执行命令的快捷键。不该生效时（在输入框里、或命令自己说现在不行）是「禁用」的，
/// 这个键就接着往上传，交给输入框、按钮这些自己处理
class _CommandAction extends ContextAction<_CommandIntent> {
  _CommandAction(this._navigatorContext);

  final BuildContext? Function() _navigatorContext;

  @override
  bool isEnabled(_CommandIntent intent, [BuildContext? context]) {
    final c = intent.command;
    if (!c.shortcutInTextField && _typing) return false;
    final target = _navigatorContext();
    if (target == null) return false;
    return c.shortcutEnabled?.call(target) ?? true;
  }

  /// 焦点在输入框里
  static bool get _typing =>
      primaryFocus?.context?.findAncestorStateOfType<EditableTextState>() !=
      null;

  @override
  Object? invoke(_CommandIntent intent, [BuildContext? context]) {
    final target = _navigatorContext();
    if (target != null) intent.command.run(target);
    return null;
  }
}
