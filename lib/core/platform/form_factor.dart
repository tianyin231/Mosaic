import 'package:flutter/foundation.dart';

/// 设备形态：决定字号、触摸区域这类「和输入方式、观看距离有关」的尺寸。
///
/// 注意和导航布局区分开：
/// - 字号、点击区域按**设备形态**定：电脑用鼠标、离屏幕远，手机用手指、拿在手里
/// - 侧栏还是 Dock 按**窗口宽度**定（见 DESIGN.md 第 9 节）。电脑窗口拖窄后会变成 Dock 布局，但字号仍然是电脑档
enum FormFactor { desktop, mobile }

/// 当前平台的设备形态。
///
/// 用的是 [defaultTargetPlatform]，测试里可以通过 `debugDefaultTargetPlatformOverride` 切换。
FormFactor get currentFormFactor => switch (defaultTargetPlatform) {
  TargetPlatform.windows ||
  TargetPlatform.macOS ||
  TargetPlatform.linux => FormFactor.desktop,
  TargetPlatform.android ||
  TargetPlatform.iOS ||
  TargetPlatform.fuchsia => FormFactor.mobile,
};
