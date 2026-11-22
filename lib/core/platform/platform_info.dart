import 'dart:io';

import 'package:flutter/foundation.dart';

/// 当前运行在哪个操作系统上。**只有 core/platform/ 里可以用 Platform.isXxx**（CONVENTIONS.md 第 7 节），
/// 其他地方都通过这里判断。
///
/// 注意和 FormFactor 的区别：FormFactor 决定字号这类「外观」，测试里可以切换；
/// 这里判断的是真实的系统，决定能不能调用系统窗口这类「能力」。
abstract final class PlatformInfo {
  static bool get isWindows => !kIsWeb && Platform.isWindows;
  static bool get isMacOS => !kIsWeb && Platform.isMacOS;
  static bool get isLinux => !kIsWeb && Platform.isLinux;
  static bool get isAndroid => !kIsWeb && Platform.isAndroid;

  /// 电脑系统（有可以拖动、缩放的窗口）
  static bool get isDesktop => isWindows || isMacOS || isLinux;
}
