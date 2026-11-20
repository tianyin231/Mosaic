import 'dart:math' as math;

import 'package:flutter/animation.dart';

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

  /// 按下时缩小到的比例
  static const double pressedScale = 0.97;

  /// 切换模块时，新页面从这个比例放大到 1（同时淡入）
  static const double moduleEnterScale = 0.98;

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
