import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/motion.dart';

/// 「正在播放」的标记：三根跳动的音量柱（歌曲列表里正在放的那首的序号位置）。
///
/// 暂停时停住；系统开了「减少动态效果」时不跳。
class LevelMeter extends StatefulWidget {
  const LevelMeter({super.key, required this.playing, this.size = 14});

  final bool playing;
  final double size;

  @override
  State<LevelMeter> createState() => _LevelMeterState();
}

class _LevelMeterState extends State<LevelMeter>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: AppMotion.levelMeter,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(LevelMeter old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (widget.playing && !still) {
      if (!_c.isAnimating) _c.repeat();
    } else {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        size: Size.square(widget.size),
        painter: _BarsPainter(_c, context.tokens.colors.accent),
      ),
    );
  }
}

class _BarsPainter extends CustomPainter {
  _BarsPainter(this.progress, this.color) : super(repaint: progress);

  final Animation<double> progress;
  final Color color;

  // 三根柱子错开相位、速度不同，看起来不那么机械
  static const _phases = [0.0, 0.35, 0.7];
  static const _speeds = [1.0, 2.0, 1.0];

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final gap = size.width / 7;
    final w = (size.width - gap * 2) / 3;
    for (var i = 0; i < 3; i++) {
      final t = (progress.value * _speeds[i] + _phases[i]) * 2 * math.pi;
      final h = size.height * (0.35 + 0.65 * (0.5 + 0.5 * math.sin(t)));
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(i * (w + gap), size.height - h, w, h),
          Radius.circular(w / 2),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) => old.color != color;
}
