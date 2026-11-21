import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/commands/command_palette.dart';
import 'package:mosaic/app/commands/commands.dart';
import 'package:mosaic/app/router.dart';
import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/core/platform/shortcuts.dart';

/// 整个 App 都能用的快捷键：Ctrl+K（⌘K）打开命令面板，以及每条命令自己的快捷键（比如 Ctrl+, 打开设置）。
///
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

    final bindings = <ShortcutActivator, VoidCallback>{
      for (final c in collectCommands(context, ref))
        if (c.shortcut != null)
          c.shortcut!: () {
            final target = navigatorContext();
            if (target != null) c.run(target);
          },
    };

    return Shortcuts(
      shortcuts: {
        AppShortcuts.commandPalette: const OpenCommandPaletteIntent(),
      },
      child: Actions(
        actions: {
          OpenCommandPaletteIntent: CallbackAction<OpenCommandPaletteIntent>(
            onInvoke: (_) {
              final target = navigatorContext();
              if (target != null) showCommandPalette(target);
              return null;
            },
          ),
        },
        child: CallbackShortcuts(
          bindings: bindings,
          // 保证一开始就有焦点，快捷键才收得到
          child: Focus(autofocus: true, child: child),
        ),
      ),
    );
  }
}
