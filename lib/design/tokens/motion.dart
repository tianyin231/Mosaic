import 'dart:math' as math;

import 'package:flutter/animation.dart';
import 'package:flutter/physics.dart';

/// 动效 tokens（DESIGN.md 第 8 节）。
///
/// - 时长动画（[micro]、[standard]）用于颜色、透明度这类简单变化
/// - 弹簧动画（[snappy]、[smooth]、[bouncy]）用于位移、缩放，可以随时打断，并能接上手势的速度
abstract final class AppMotion {
  /// 悬停、颜色变化
  static const Duration micro = Duration(milliseconds: 120);
  static const Curve microCurve = Curves.easeOut;

  /// 普通过渡
  static const Duration standard = Duration(milliseconds: 220);
  static const Curve standardCurve = Curves.easeInOutCubic;

  /// 按钮、开关、选中：响应 0.30 秒，阻尼比 0.90
  static final SpringDescription snappy = spring(
    response: 0.30,
    dampingRatio: 0.90,
  );

  /// 页面切换、展开收起：响应 0.45 秒，阻尼比 1.00（不回弹）
  static final SpringDescription smooth = spring(
    response: 0.45,
    dampingRatio: 1.00,
  );

  /// Dock 图标等少数有趣味的地方：响应 0.50 秒，阻尼比 0.75（轻微回弹）
  static final SpringDescription bouncy = spring(
    response: 0.50,
    dampingRatio: 0.75,
  );

  /// Sheet 弹出和收起（原型：460ms，iOS 风格的减速曲线）
  static const Duration sheet = Duration(milliseconds: 460);

  /// 弹窗、命令面板、菜单这类浮层的出现（原型：240ms）
  static const Duration popover = Duration(milliseconds: 240);

  /// Sheet 和浮层用的曲线：开始快、结束很柔和（原型里的 cubic-bezier(0.32, 0.72, 0, 1)）
  static const Curve popoverCurve = Cubic(0.32, 0.72, 0, 1);

  /// 鼠标停在图标按钮上多久后显示文字提示
  static const Duration tooltipDelay = Duration(milliseconds: 600);

  /// 轻提示（Toast）显示多久后自动消失
  static const Duration toastDuration = Duration(milliseconds: 2000);

  /// 读东西时，过了这么久还没好才显示「正在读取…」（快的时候不闪一下）
  static const Duration loadingDelay = Duration(milliseconds: 300);

  /// 「正在播放」的跳动音量柱跳一个来回的时长
  static const Duration levelMeter = Duration(milliseconds: 1000);

  /// 正在播放页背景的色块缓慢流动，转一圈的时长
  static const Duration ambient = Duration(seconds: 24);

  /// 用户自己滚动歌词以后，多久再自动跟着当前行滚
  static const Duration lyricsResumeFollow = Duration(seconds: 3);

  /// 页面切换（模块内推入新页面）的时长：smooth 弹簧大约这么久停稳
  static const Duration page = Duration(milliseconds: 500);

  /// 页面切换的曲线：用 smooth 弹簧算出来的（给只接受「时长 + 曲线」的地方用，比如页面路由）
  static final Curve pageCurve = SpringCurve(smooth, page);

  /// 按下时缩小到的比例
  static const double pressedScale = 0.97;

  /// 弹窗、菜单出现时从这个比例放大到 1
  static const double popoverEnterScale = 0.96;

  /// 切换模块时，新页面从这个比例放大到 1（同时淡入）
  static const double moduleEnterScale = 0.98;

  /// 模块内推入新页面时，旧页面在动画的前多少比例里淡出（页面没有底色，旧页面要让开，免得两层内容叠在一起）
  static const double pageOutgoingFadeEnd = 0.6;

  /// 把「响应时间 + 阻尼比」（和 SwiftUI 的参数一样，好理解）换算成 Flutter 的弹簧参数。
  ///
  /// - [response]：弹簧大约多久完成一次振荡，单位秒，越小越快
  /// - [dampingRatio]：1 = 不回弹；小于 1 会稍微冲过头再弹回来
  ///
  /// 质量取 1：`stiffness = (2π / response)²`，`damping = 4π × dampingRatio / response`。
  static SpringDescription spring({
    required double response,
    required double dampingRatio,
  }) {
    final omega = 2 * math.pi / response;
    return SpringDescription(
      mass: 1,
      stiffness: omega * omega,
      damping: 2 * dampingRatio * omega,
    );
  }
}

/// 把弹簧动画「压」成固定时长的曲线。
///
/// 有些地方（页面路由、隐式动画）只能给「时长 + 曲线」，不能直接用弹簧。
/// 这个曲线在 [duration] 内走完弹簧从 0 到 1 的过程，视觉上和弹簧一样。
class SpringCurve extends Curve {
  SpringCurve(this.spring, this.duration)
    : _simulation = SpringSimulation(spring, 0, 1, 0);

  final SpringDescription spring;
  final Duration duration;
  final SpringSimulation _simulation;

  @override
  double transformInternal(double t) => _simulation.x(
    t * duration.inMicroseconds / Duration.microsecondsPerSecond,
  );
}
