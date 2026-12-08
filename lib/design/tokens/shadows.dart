import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// 阴影 tokens（DESIGN.md 第 6 节）。这里只有「外阴影」，描边颜色在 AppColors 里。
///
/// ⚠️ Flutter 的 BoxShadow 会画满整个形状（包括组件下面），CSS 的 box-shadow 只画在外面。
/// 半透明的卡片和浮层如果直接用 BoxShadow，阴影会从组件中间透出来、把它弄脏。
/// 这类组件要用「挖掉中间、只画外面」的阴影（P1-3 做基础组件时处理）。
@immutable
class AppShadows {
  const AppShadows({
    required this.card,
    required this.floating,
    required this.modal,
    required this.window,
    required this.thumb,
    required this.knob,
  });

  factory AppShadows.of(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    return AppShadows(
      // UI-3：一层贴边的 + 一层柔和散开的，卡片从底色里浮起来一点
      card: dark
          ? const <BoxShadow>[]
          : <BoxShadow>[_shadow(1, 2, 0.04), _shadow(4, 14, 0.06)],
      floating: <BoxShadow>[_shadow(8, 24, dark ? 0.45 : 0.12)],
      modal: <BoxShadow>[_shadow(20, 48, dark ? 0.55 : 0.18)],
      window: <BoxShadow>[_shadow(30, 80, dark ? 0.55 : 0.22)],
      thumb: dark
          ? <BoxShadow>[_shadow(1, 2, 0.40)]
          : <BoxShadow>[
              _shadow(1, 2, 0.12),
              const BoxShadow(color: Color(0x0F000000), spreadRadius: 0.5),
            ],
      knob: <BoxShadow>[_shadow(1, 3, 0.25)],
    );
  }

  /// 层级 1：卡片（深色模式下没有阴影，只靠描边）
  final List<BoxShadow> card;

  /// 层级 2：菜单、Dock、迷你播放条
  final List<BoxShadow> floating;

  /// 层级 3：弹窗、Sheet
  final List<BoxShadow> modal;

  /// 桌面窗口
  final List<BoxShadow> window;

  /// 分段控件的选中块
  final List<BoxShadow> thumb;

  /// 开关的圆形滑块
  final List<BoxShadow> knob;

  static AppShadows lerp(AppShadows a, AppShadows b, double t) {
    List<BoxShadow> l(List<BoxShadow> x, List<BoxShadow> y) =>
        BoxShadow.lerpList(x, y, t)!;
    return AppShadows(
      card: l(a.card, b.card),
      floating: l(a.floating, b.floating),
      modal: l(a.modal, b.modal),
      window: l(a.window, b.window),
      thumb: l(a.thumb, b.thumb),
      knob: l(a.knob, b.knob),
    );
  }

  /// 黑色阴影：向下偏移 [dy]，模糊 [blur]，不透明度 [opacity]。
  /// 原型（CSS）里的 blur 值直接照搬成 blurRadius：两边换算成高斯模糊的方式略有差别，看起来基本一样。
  static BoxShadow _shadow(double dy, double blur, double opacity) => BoxShadow(
    color: Color.from(alpha: opacity, red: 0, green: 0, blue: 0),
    offset: Offset(0, dy),
    blurRadius: blur,
  );
}
