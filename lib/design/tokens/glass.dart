import 'dart:ui';

import 'package:flutter/foundation.dart';

/// 浮层毛玻璃（DESIGN.md 7.1、7.2）。
///
/// 浮层 = 背景模糊 + 半透明底色 + 1px separator 描边 + 顶部 1px highlight。
/// 用户设置的「浮层毛玻璃」强度（0–100）决定模糊半径和底色的不透明度；调到 0 就全部变成实色。
@immutable
class AppGlass {
  const AppGlass({
    required this.strength,
    required this.blurSigma,
    required this.dock,
    required this.sidebar,
    required this.popover,
  });

  factory AppGlass.resolve({
    required Brightness brightness,
    required double strength,
  }) {
    final dark = brightness == Brightness.dark;
    final s = strength.clamp(minStrength, maxStrength);
    final k = s / 100;
    // 浮层底色：DESIGN.md 第 2 节的 glassFloat、glassSide
    final float = dark ? const Color(0xFF2C2C30) : const Color(0xFFFFFFFF);
    // 侧栏比内容区的底色浅一点，左右自然分开（UI-3）
    final side = dark ? const Color(0xFF1B1B1E) : const Color(0xFFF8F8FA);
    return AppGlass(
      strength: s,
      blurSigma: (k * 30).roundToDouble(),
      dock: float.withValues(alpha: 1 - k * 0.36),
      sidebar: side.withValues(alpha: 1 - k * 0.5),
      popover: float.withValues(alpha: 1 - k * 0.22),
    );
  }

  static const double minStrength = 0;
  static const double maxStrength = 100;

  /// 背景模糊之后再把饱和度提高到 180%，透出来的颜色更通透
  static const double saturation = 1.8;

  /// 实际生效的强度（0–100）
  final double strength;

  /// 模糊的 sigma = 强度 × 0.3（0–30）。为 0 时不要用 BackdropFilter，省性能
  final double blurSigma;

  /// Dock、迷你播放条、标题栏和工具栏的底色
  final Color dock;

  /// 侧栏的底色（侧栏直接透出桌面或背景图，见 DESIGN.md 7.1）
  final Color sidebar;

  /// 弹窗、菜单、Sheet、命令面板的底色
  final Color popover;

  /// 是否需要实时模糊
  bool get blurs => blurSigma > 0;

  static AppGlass lerp(AppGlass a, AppGlass b, double t) => AppGlass(
    strength: lerpDouble(a.strength, b.strength, t)!,
    blurSigma: lerpDouble(a.blurSigma, b.blurSigma, t)!,
    dock: Color.lerp(a.dock, b.dock, t)!,
    sidebar: Color.lerp(a.sidebar, b.sidebar, t)!,
    popover: Color.lerp(a.popover, b.popover, t)!,
  );
}
