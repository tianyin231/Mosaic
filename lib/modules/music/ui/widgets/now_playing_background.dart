import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/motion.dart';
import 'package:mosaic/modules/music/domain/cover_palette.dart';

/// 正在播放页的背景：封面里的 3 个颜色做成柔和的大色块，缓慢流动；上面盖一层黑色遮罩，
/// 深浅按颜色算好，白字一定看得清（对比度 ≥ 4.5，见 [scrimOpacityFor]）。
///
/// - 用径向渐变画「模糊」的色块，不用实时模糊滤镜（省性能）
/// - 系统开了「减少动态效果」时色块不动
/// - [palette] 为 null（没有封面、设置里关掉了）时是深灰底
/// - 换歌时新背景淡入
class NowPlayingBackground extends StatelessWidget {
  const NowPlayingBackground({super.key, required this.palette});

  final CoverPalette? palette;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return AnimatedSwitcher(
      duration: AppMotion.page,
      child: p == null
          ? ColoredBox(
              key: const ValueKey('plain'),
              color: context.tokens.colors.bgSurface,
              child: const SizedBox.expand(),
            )
          : _Flowing(key: ValueKey(p.colors.join(',')), palette: p),
    );
  }
}

class _Flowing extends StatefulWidget {
  const _Flowing({super.key, required this.palette});

  final CoverPalette palette;

  @override
  State<_Flowing> createState() => _FlowingState();
}

class _FlowingState extends State<_Flowing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: AppMotion.ambient,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (still) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      painter: _BlobsPainter(_c, widget.palette),
      child: const SizedBox.expand(),
    ),
  );
}

class _BlobsPainter extends CustomPainter {
  _BlobsPainter(this.t, this.palette)
    : colors = [for (final c in palette.colors) Color(c)],
      scrim = Color.fromRGBO(0, 0, 0, palette.scrimOpacity),
      super(repaint: t);

  final Animation<double> t;
  final CoverPalette palette;
  final List<Color> colors;
  final Color scrim;

  // 每个色块绕着自己的中心慢慢转：中心（相对位置）、转的半径、相位
  static const _paths = [
    (Offset(0.25, 0.25), 0.18, 0.0),
    (Offset(0.8, 0.35), 0.22, 2.1),
    (Offset(0.45, 0.85), 0.2, 4.2),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final base = Color.lerp(colors.first, const Color(0xFF000000), 0.5)!;
    canvas.drawRect(rect, Paint()..color = base);
    final r = size.longestSide * 0.75;
    final a = t.value * 2 * math.pi;
    for (var i = 0; i < colors.length && i < _paths.length; i++) {
      final (center, orbit, phase) = _paths[i];
      final c = Offset(
        (center.dx + orbit * math.cos(a + phase)) * size.width,
        (center.dy + orbit * math.sin(a * (i.isEven ? 1 : -1) + phase)) *
            size.height,
      );
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = RadialGradient(
            colors: [colors[i], colors[i].withValues(alpha: 0)],
          ).createShader(Rect.fromCircle(center: c, radius: r)),
      );
    }
    canvas.drawRect(rect, Paint()..color = scrim);
  }

  @override
  bool shouldRepaint(_BlobsPainter old) => old.palette != palette;
}
