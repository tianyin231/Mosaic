import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/controls.dart';
import 'package:mosaic/design/tokens/motion.dart';

/// 进度条：浅灰轨道 + 强调色，两头是圆的。[value] 是 0–1，超出的按边界算。
///
/// 值变化时平滑过渡；系统开了「减少动态效果」就直接到位
class AppProgressBar extends StatelessWidget {
  const AppProgressBar({super.key, required this.value, this.semanticLabel});

  final double value;

  /// 读屏读出的名字，百分比自动加上
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.tokens.colors;
    return _Animated(
      value: value,
      semanticLabel: semanticLabel,
      builder: (v) => CustomPaint(
        size: const Size(double.infinity, ControlSizes.progressBarHeight),
        painter: _BarPainter(value: v, track: c.fillStrong, bar: c.accentFill),
      ),
    );
  }
}

/// 环形进度：从正上方顺时针走。中间可以放东西（比如倒计时）。
///
/// 小的环（验证码的倒计时）把 [stroke] 调细；[color] 换掉已走部分的颜色（比如快到时间时变红）。
class AppProgressRing extends StatelessWidget {
  const AppProgressRing({
    super.key,
    required this.value,
    this.size = ControlSizes.progressRing,
    this.stroke = ControlSizes.progressRingStroke,
    this.color,
    this.semanticLabel,
    this.child,
  });

  final double value;

  /// 外圈直径
  final double size;

  /// 环的粗细
  final double stroke;

  /// 已走部分的颜色，默认 accentFill
  final Color? color;
  final String? semanticLabel;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final c = context.tokens.colors;
    return _Animated(
      value: value,
      semanticLabel: semanticLabel,
      builder: (v) => CustomPaint(
        size: Size.square(size),
        painter: _RingPainter(
          value: v,
          track: c.fillStrong,
          bar: color ?? c.accentFill,
          stroke: stroke,
        ),
        child: SizedBox.square(
          dimension: size,
          child: Padding(
            padding: EdgeInsets.all(stroke * 2),
            child: Center(child: child),
          ),
        ),
      ),
    );
  }
}

/// 值平滑过渡 + 读屏。没有限制宽度的地方（比如 Row 里）进度条自己占不满，由外面给宽度
class _Animated extends StatelessWidget {
  const _Animated({
    required this.value,
    required this.semanticLabel,
    required this.builder,
  });

  final double value;
  final String? semanticLabel;
  final Widget Function(double value) builder;

  @override
  Widget build(BuildContext context) {
    final target = value.isNaN ? 0.0 : value.clamp(0.0, 1.0);
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Semantics(
      label: semanticLabel,
      value: '${(target * 100).round()}%',
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: target),
        duration: reduceMotion ? Duration.zero : AppMotion.standard,
        curve: AppMotion.standardCurve,
        builder: (context, v, _) => builder(v),
      ),
    );
  }
}

class _BarPainter extends CustomPainter {
  const _BarPainter({
    required this.value,
    required this.track,
    required this.bar,
  });

  final double value;
  final Color track;
  final Color bar;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = Radius.circular(size.height / 2);
    final full = RRect.fromRectAndRadius(Offset.zero & size, radius);
    canvas.drawRRect(full, Paint()..color = track);
    if (value <= 0) return;
    // 剪在轨道里画：值很小时也是圆头，不会变成一个竖着的椭圆
    canvas
      ..save()
      ..clipRRect(full)
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, 0, size.width * value, size.height),
          radius,
        ),
        Paint()..color = bar,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_BarPainter old) =>
      old.value != value || old.track != track || old.bar != bar;
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.value,
    required this.track,
    required this.bar,
    required this.stroke,
  });

  final double value;
  final Color track;
  final Color bar;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, math.pi * 2, false, paint..color = track);
    if (value <= 0) return;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * value,
      false,
      paint..color = bar,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value ||
      old.track != track ||
      old.bar != bar ||
      old.stroke != stroke;
}
