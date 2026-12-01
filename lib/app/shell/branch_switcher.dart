import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/shell/keep_alive_switcher.dart';
import 'package:mosaic/app/shell/shell_destinations.dart';
import 'package:mosaic/core/module/module_layout.dart';

/// 放各个模块页面的容器（StatefulShellRoute 的 navigatorContainerBuilder）。
///
/// - 每个模块的页面切走后保留，切换时有入场动画（见 [KeepAliveSwitcher]）
/// - 被关掉的模块，它的页面直接销毁，不再占内存
class BranchSwitcher extends ConsumerWidget {
  const BranchSwitcher({
    super.key,
    required this.currentIndex,
    required this.children,
  });

  final int currentIndex;
  final List<Widget> children;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final branchIds = ref.watch(shellBranchIdsProvider);
    final layout = ref.watch(moduleLayoutProvider);
    return KeepAliveSwitcher(
      current: currentIndex,
      pages: {
        for (var i = 0; i < children.length; i++)
          // 脚本插件那个分支里有很多插件，由 PluginPages 自己管哪些还开着
          if (branchIds[i] == scriptBranchId || layout.isEnabled(branchIds[i]))
            i: children[i],
      },
    );
  }
}
