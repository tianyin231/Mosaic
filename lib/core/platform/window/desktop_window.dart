import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 窗口材质（DESIGN.md 7.3）：窗口怎么透出桌面。只在电脑上有。
///
/// 枚举名会用来保存设置，定下来就不要改。
enum WindowMaterial {
  /// 普通的实色窗口
  opaque,

  /// 云母：透出模糊得很厉害的桌面壁纸颜色（Windows 11）
  mica,

  /// 亚克力：透出模糊的桌面（Windows 10 1803+ / Windows 11）
  acrylic,

  /// 透明：直接透出桌面，不模糊
  transparent,
}

/// 当前的桌面窗口；手机上、以及测试里默认是 null（没有可以控制的窗口）。
///
/// 启动时在 ProviderScope 里覆盖成真正的实现（见 main.dart）。
final desktopWindowProvider = Provider<DesktopWindow?>((ref) => null);

/// 桌面窗口能做的事。外壳里的标题栏、窗口按钮通过它控制窗口。
abstract interface class DesktopWindow {
  /// 窗口按钮由系统画（macOS 的红绿灯），外壳只要留出位置，不用自己画
  bool get usesNativeButtons;

  /// 是否最大化（窗口按钮要据此显示「最大化」还是「还原」）
  ValueListenable<bool> get maximized;

  Future<void> minimize();

  /// 最大化 ↔ 还原
  Future<void> toggleMaximize();

  Future<void> close();

  /// 把窗口拿到最前面（最小化了就先还原）：用户点了系统通知时用
  Future<void> bringToFront();

  /// 按住标题栏拖动窗口（在按下的那一刻调用）
  Future<void> startDragging();

  /// 设置窗口材质。系统不支持时会退回别的（比如 Windows 10 不支持云母，退回不透明），
  /// 返回**实际生效**的材质。[dark] 是当前是否深色模式（系统材质的底色跟着变）
  Future<WindowMaterial> setMaterial(
    WindowMaterial material, {
    required bool dark,
  });
}
