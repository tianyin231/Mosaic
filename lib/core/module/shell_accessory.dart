import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;

import 'package:mosaic/core/module/module_context.dart';

/// 外壳挂件放在哪（P2-9）。
enum ShellAccessorySlot {
  /// 电脑：浮在内容区底部的一条（高 [AppLayout.shellBarHeight]，外壳画好位置，挂件自己画玻璃底）
  desktopBar,

  /// 手机：和 Dock 合成一块玻璃的上面那一行（高 [AppLayout.dockAccessoryHeight]，玻璃由外壳画）。
  /// 往下滚动时外壳把它和一个导航圆按钮收成一行，挂件内容不变
  dockRow,
}

/// 外壳挂件：模块放在所有页面上面的东西，比如音乐的迷你播放条（docs/modules/music.md 第 4 节）。
///
/// 外壳负责摆放和给页面留出底部空间，模块只管内容。**只在模块初始化好以后才显示**：
/// 外壳不会为了显示挂件去初始化模块，除非 [initEarly] 说要。
/// 同一时间只显示一个挂件（按模块在导航里的顺序，第一个 [visible] 的）。
@immutable
class ShellAccessory {
  const ShellAccessory({
    required this.visible,
    required this.build,
    this.initEarly,
  });

  /// 现在要不要显示（比如播放队列是空的时不显示）。模块初始化好以后外壳才会 watch 它
  final ProviderListenable<bool> visible;

  /// 画挂件的内容
  final Widget Function(BuildContext context, ShellAccessorySlot slot) build;

  /// App 启动后（第一帧画完）要不要马上在后台初始化模块，让挂件早点出来（比如上次在放歌）。
  /// 只能读设置，不能依赖 init 里才准备好的东西
  final bool Function(ModuleContext context)? initEarly;
}
