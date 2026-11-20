import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import 'package:mosaic/design/components/app_shape.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/glass.dart';
import 'package:mosaic/design/tokens/motion.dart';

/// 一块带圆角的「面」：底色、1px 描边、顶部 1px 高光、外阴影，可选背景模糊。
///
/// 卡片、按钮、浮层都用它来画，保证各处的描边、高光、阴影画法一致。
/// 阴影只画在形状外面（CSS 的效果），半透明的面不会被自己的阴影弄脏（DESIGN.md 第 6 节）。
class AppSurface extends StatelessWidget {
  const AppSurface({
    super.key,
    required this.radius,
    this.color,
    this.strokeColor,
    this.highlightColor,
    this.shadows = const <BoxShadow>[],
    this.blurSigma = 0,
    this.saturation = 1,
    this.padding,
    this.clipContent = false,
    this.child,
  });

  final double radius;

  /// 底色，可以是半透明的
  final Color? color;

  /// 沿着内边缘的 1px 描边
  final Color? strokeColor;

  /// 顶部 1px 高光
  final Color? highlightColor;

  /// 外阴影，只画在形状外面
  final List<BoxShadow> shadows;

  /// 背景模糊的强度（sigma），0 = 不模糊
  final double blurSigma;

  /// 背景模糊后再调整饱和度，1 = 不变
  final double saturation;

  final EdgeInsetsGeometry? padding;

  /// 是否按形状裁掉超出的内容（比如图片的四角）。用了背景模糊时一定会裁剪
  final bool clipContent;

  final Widget? child;

  @override
  Widget build(BuildContext context) {
    Widget content = CustomPaint(
      painter: _FacePainter(
        radius: radius,
        color: color,
        strokeColor: strokeColor,
        highlightColor: highlightColor,
      ),
      child: padding == null ? child : Padding(padding: padding!, child: child),
    );
    if (blurSigma > 0) {
      content = BackdropFilter(
        filter: _glassFilter(blurSigma, saturation),
        child: content,
      );
    }
    if (blurSigma > 0 || clipContent) {
      content = AppShape.clip(radius: radius, child: content);
    }
    if (shadows.isNotEmpty) {
      content = CustomPaint(
        painter: _OuterShadowPainter(radius: radius, shadows: shadows),
        child: content,
      );
    }
    return content;
  }
}

/// 底色变化时用 micro（120ms）渐变过去，不是一下跳变。悬停、按下这类状态变化用它。
class AnimatedSurface extends StatelessWidget {
  const AnimatedSurface({
    super.key,
    required this.radius,
    required this.color,
    this.child,
  });

  final double radius;
  final Color color;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<Color?>(
      tween: ColorTween(end: color),
      duration: AppMotion.micro,
      curve: AppMotion.microCurve,
      builder: (context, value, child) =>
          AppSurface(radius: radius, color: value, child: child),
      child: child,
    );
  }
}

/// 毛玻璃浮层的种类，决定底色的不透明度（DESIGN.md 7.2）。
enum GlassKind {
  /// Dock、迷你播放条、标题栏和工具栏
  bar,

  /// 侧栏（直接透出桌面或背景图）
  sidebar,

  /// 弹窗、菜单、Sheet、命令面板、轻提示
  popover,
}

/// 毛玻璃浮层：背景模糊 + 半透明底色 + 描边 + 顶部高光 + 阴影。
///
/// 模糊强度和底色跟着用户的「浮层毛玻璃」设置走；调到 0 时不做实时模糊，省性能。
/// 同一屏最多 2 层实时模糊（DESIGN.md 7.4）。
///
/// 侧栏比较特殊：没有描边和高光（右边的分隔线由外壳画），而且只在窗口能透出后面时才模糊。
class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.kind,
    required this.child,
    this.radius,
    this.shadows,
    this.padding,
  });

  final GlassKind kind;
  final Widget child;

  /// 圆角，默认：侧栏 0，其他 xl
  final double? radius;

  /// 阴影，默认：bar 用层级 2，popover 用层级 3，侧栏没有阴影
  final List<BoxShadow>? shadows;

  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final glass = t.glass;
    final sidebar = kind == GlassKind.sidebar;
    return AppSurface(
      radius: radius ?? (kind == GlassKind.sidebar ? 0 : t.radii.xl),
      color: switch (kind) {
        GlassKind.bar => glass.dock,
        GlassKind.sidebar => glass.sidebar,
        GlassKind.popover => glass.popover,
      },
      strokeColor: sidebar ? null : t.colors.separator,
      highlightColor: sidebar ? null : t.colors.highlight,
      shadows:
          shadows ??
          switch (kind) {
            GlassKind.bar => t.shadows.floating,
            GlassKind.sidebar => const <BoxShadow>[],
            GlassKind.popover => t.shadows.modal,
          },
      blurSigma: sidebar && !t.seeThrough ? 0 : glass.blurSigma,
      saturation: AppGlass.saturation,
      padding: padding,
      child: child,
    );
  }
}

/// 先模糊、再提高饱和度（和 CSS 的 `saturate(180%) blur(...)` 效果一样）。
ui.ImageFilter _glassFilter(double sigma, double saturation) {
  final blur = ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma);
  if (saturation == 1) return blur;
  final s = saturation;
  // 标准的饱和度矩阵（和 CSS / SVG 的 saturate 一样）
  final matrix = <double>[
    0.213 + 0.787 * s, 0.715 - 0.715 * s, 0.072 - 0.072 * s, 0, 0, //
    0.213 - 0.213 * s, 0.715 + 0.285 * s, 0.072 - 0.072 * s, 0, 0, //
    0.213 - 0.213 * s, 0.715 - 0.715 * s, 0.072 + 0.928 * s, 0, 0, //
    0, 0, 0, 1, 0, //
  ];
  return ui.ImageFilter.compose(
    outer: ui.ColorFilter.matrix(matrix),
    inner: blur,
  );
}

/// 画底色、描边和顶部高光。这三样都在形状里面，内容盖在它们上面。
class _FacePainter extends CustomPainter {
  const _FacePainter({
    required this.radius,
    this.color,
    this.strokeColor,
    this.highlightColor,
  });

  final double radius;
  final Color? color;
  final Color? strokeColor;
  final Color? highlightColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final shape = AppShape.path(rect, radius);
    if (color != null && color!.a > 0) {
      canvas.drawPath(shape, Paint()..color = color!);
    }
    if (strokeColor != null && strokeColor!.a > 0) {
      final inner = AppShape.path(rect.deflate(1), math.max(0, radius - 1));
      canvas.drawPath(
        Path.combine(PathOperation.difference, shape, inner),
        Paint()..color = strokeColor!,
      );
    }
    if (highlightColor != null && highlightColor!.a > 0) {
      // 形状减去「往下挪 1px 的形状」= 顶部一条贴着圆角走的细线
      canvas.drawPath(
        Path.combine(
          PathOperation.difference,
          shape,
          shape.shift(const Offset(0, 1)),
        ),
        Paint()..color = highlightColor!,
      );
    }
  }

  @override
  bool shouldRepaint(_FacePainter old) =>
      old.radius != radius ||
      old.color != color ||
      old.strokeColor != strokeColor ||
      old.highlightColor != highlightColor;
}

/// 只画在形状外面的阴影：先把形状挖掉，再画阴影。
class _OuterShadowPainter extends CustomPainter {
  const _OuterShadowPainter({required this.radius, required this.shadows});

  final double radius;
  final List<BoxShadow> shadows;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    var reach = 0.0;
    for (final s in shadows) {
      reach = math.max(
        reach,
        s.blurRadius * 2 + s.spreadRadius + s.offset.distance,
      );
    }
    canvas.save();
    canvas.clipPath(
      Path.combine(
        PathOperation.difference,
        Path()..addRect(rect.inflate(reach + 1)),
        AppShape.path(rect, radius),
      ),
    );
    for (final s in shadows) {
      final r = rect.shift(s.offset).inflate(s.spreadRadius);
      canvas.drawPath(
        AppShape.path(r, math.max(0, radius + s.spreadRadius)),
        s.toPaint(),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_OuterShadowPainter old) =>
      old.radius != radius || !_sameShadows(old.shadows, shadows);

  static bool _sameShadows(List<BoxShadow> a, List<BoxShadow> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
