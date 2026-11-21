import 'dart:collection';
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

/// 交互状态变化时（悬停、按下、选中……），底色用 micro（120ms）渐变过去，不是一下跳变。
///
/// 只有 [stateKey] 变了才播放渐变。如果只是颜色变了、状态没变（比如切换浅色/深色时
/// 整个主题在渐变），颜色直接跟上，不再叠一层动画——否则主题渐变的每一帧都会让
/// 每个按钮重新开始一段动画，切换主题时会卡。
class AnimatedSurface extends StatefulWidget {
  const AnimatedSurface({
    super.key,
    required this.radius,
    required this.color,
    this.stateKey,
    this.child,
  });

  final double radius;
  final Color color;

  /// 交互状态，比如 `(states.key, selected)`。为 null 时从不播放渐变
  final Object? stateKey;

  final Widget? child;

  @override
  State<AnimatedSurface> createState() => _AnimatedSurfaceState();
}

class _AnimatedSurfaceState extends State<AnimatedSurface>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: AppMotion.micro,
    value: 1,
  );
  late Color _from = widget.color;

  Color _shown(Color target) => _anim.isAnimating
      ? Color.lerp(_from, target, AppMotion.microCurve.transform(_anim.value))!
      : target;

  @override
  void didUpdateWidget(AnimatedSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.stateKey != widget.stateKey &&
        widget.stateKey != null &&
        oldWidget.color != widget.color) {
      _from = _shown(oldWidget.color);
      _anim.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (context, child) => AppSurface(
        radius: widget.radius,
        color: _shown(widget.color),
        child: child,
      ),
      child: widget.child,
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
      blurSigma: sidebar && !t.sidebarBlurs ? 0 : glass.blurSigma,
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

/// 一个尺寸 + 圆角对应的各种路径，算一次以后缓存起来。
///
/// 主题渐变、悬停变色时，每一帧都要重画，但形状本身没变。
/// 高光和阴影裁剪要做路径「相减」运算，比较耗时，所以只算一次。
class _Geometry {
  _Geometry(Size size, this.radius) : rect = Offset.zero & size {
    shape = AppShape.path(rect, radius);
  }

  final Rect rect;
  final double radius;
  late final Path shape;

  /// 描边：沿着往里缩 0.5px 的轮廓画 1px 的线，正好是贴着内边缘的 1px（不用做相减运算）
  late final Path stroke = AppShape.path(
    rect.deflate(0.5),
    math.max(0, radius - 0.5),
  );

  /// 形状减去「往下挪 1px 的形状」= 顶部一条贴着圆角走的细线
  late final Path highlight = Path.combine(
    PathOperation.difference,
    shape,
    shape.shift(const Offset(0, 1)),
  );

  final Map<double, Path> _shadowClips = {};
  final Map<(Offset, double), Path> _shadowShapes = {};

  /// 阴影的裁剪区：一个足够大的矩形挖掉形状本身
  Path shadowClip(double reach) => _shadowClips[reach] ??= Path.combine(
    PathOperation.difference,
    Path()..addRect(rect.inflate(reach + 1)),
    shape,
  );

  /// 某一层阴影的形状（按偏移和扩散调整过）
  Path shadowShape(Offset offset, double spread) =>
      _shadowShapes[(offset, spread)] ??= AppShape.path(
        rect.shift(offset).inflate(spread),
        math.max(0, radius + spread),
      );

  static final LinkedHashMap<(double, double, double), _Geometry> _cache =
      LinkedHashMap();
  static const int _cacheLimit = 256;

  /// 取缓存（最近用过的留下，最多 256 个）。
  static _Geometry of(Size size, double radius) {
    final key = (size.width, size.height, radius);
    final hit = _cache.remove(key);
    if (hit != null) return _cache[key] = hit;
    final created = _cache[key] = _Geometry(size, radius);
    if (_cache.length > _cacheLimit) _cache.remove(_cache.keys.first);
    return created;
  }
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
    final g = _Geometry.of(size, radius);
    if (color != null && color!.a > 0) {
      canvas.drawPath(g.shape, Paint()..color = color!);
    }
    if (strokeColor != null && strokeColor!.a > 0) {
      canvas.drawPath(
        g.stroke,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = strokeColor!,
      );
    }
    if (highlightColor != null && highlightColor!.a > 0) {
      canvas.drawPath(g.highlight, Paint()..color = highlightColor!);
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
    final g = _Geometry.of(size, radius);
    var reach = 0.0;
    for (final s in shadows) {
      reach = math.max(
        reach,
        s.blurRadius * 2 + s.spreadRadius + s.offset.distance,
      );
    }
    canvas.save();
    canvas.clipPath(g.shadowClip(reach.ceilToDouble()));
    for (final s in shadows) {
      canvas.drawPath(g.shadowShape(s.offset, s.spreadRadius), s.toPaint());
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
