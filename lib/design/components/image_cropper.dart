import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/controls.dart';
import 'package:mosaic/l10n/l10n.dart';

/// 裁剪框：图片完整显示，上面一个固定比例的方框，框外变暗。
///
/// - 按住框里面拖动：移动位置；按住四个角拖动：改大小（保持比例，对角不动）
/// - 键盘：方向键移动（每次 1%）
/// - 框始终在图片里面，最小是图片短边的 15%
///
/// 裁剪区域用**相对图片的比例**表示（0–1），和图片的实际像素无关，
/// 所以可以拿缩小过的预览图来框选，再按比例去裁原图。
class AppImageCropper extends StatefulWidget {
  const AppImageCropper({
    super.key,
    required this.image,
    required this.aspectRatio,
    required this.onChanged,
    this.initial,
    this.semanticLabel,
  });

  /// 显示用的图片（可以是缩小过的预览）
  final ui.Image image;

  /// 裁剪框的宽高比（按实际像素算，比如窗口 1280 × 800 就是 1.6）
  final double aspectRatio;

  /// 一开始的区域；不给时是居中、尽量大的那个
  final Rect? initial;

  /// 每次改动后调用，参数是相对图片的比例（0–1）
  final ValueChanged<Rect> onChanged;

  /// 读屏文字，不给时是「裁剪区域」
  final String? semanticLabel;

  /// 图片里放得下的、比例为 [aspectRatio] 的最大区域（居中），用相对比例表示
  static Rect largestCentered(Size imageSize, double aspectRatio) {
    final imageAspect = imageSize.width / imageSize.height;
    if (imageAspect > aspectRatio) {
      final w = aspectRatio / imageAspect;
      return Rect.fromLTWH((1 - w) / 2, 0, w, 1);
    }
    final h = imageAspect / aspectRatio;
    return Rect.fromLTWH(0, (1 - h) / 2, 1, h);
  }

  @override
  State<AppImageCropper> createState() => _AppImageCropperState();
}

enum _Drag { none, move, topLeft, topRight, bottomLeft, bottomRight }

class _AppImageCropperState extends State<AppImageCropper> {
  late Rect _crop =
      widget.initial ??
      AppImageCropper.largestCentered(_imageSize, widget.aspectRatio);
  _Drag _drag = _Drag.none;
  MouseCursor _cursor = MouseCursor.defer;
  final FocusNode _focus = FocusNode();
  bool _focusVisible = false;

  Size get _imageSize =>
      Size(widget.image.width.toDouble(), widget.image.height.toDouble());

  /// 相对比例下的宽高比：宽 / 高（相对值）= 像素宽高比 × 图片高 / 图片宽
  double get _relativeAspect =>
      widget.aspectRatio * _imageSize.height / _imageSize.width;

  double get _minWidth {
    final minSide =
        ControlSizes.cropMinFraction *
        math.min(_imageSize.width, _imageSize.height);
    // 最小的框：短的那条边至少是 minSide 像素
    final minW = math.max(minSide, minSide * widget.aspectRatio);
    return minW / _imageSize.width;
  }

  @override
  void didUpdateWidget(AppImageCropper oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.image != widget.image ||
        oldWidget.aspectRatio != widget.aspectRatio) {
      _crop =
          widget.initial ??
          AppImageCropper.largestCentered(_imageSize, widget.aspectRatio);
    }
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _set(Rect crop) {
    setState(() => _crop = crop);
    widget.onChanged(crop);
  }

  /// 图片在控件里显示的位置（完整显示、居中）
  Rect _imageRectIn(Size box) {
    final fitted = applyBoxFit(BoxFit.contain, _imageSize, box).destination;
    return Alignment.center.inscribe(fitted, Offset.zero & box);
  }

  Rect _toDisplay(Rect crop, Rect image) => Rect.fromLTWH(
    image.left + crop.left * image.width,
    image.top + crop.top * image.height,
    crop.width * image.width,
    crop.height * image.height,
  );

  _Drag _hit(Offset p, Rect display, double hit) {
    final corners = {
      _Drag.topLeft: display.topLeft,
      _Drag.topRight: display.topRight,
      _Drag.bottomLeft: display.bottomLeft,
      _Drag.bottomRight: display.bottomRight,
    };
    for (final MapEntry(key: drag, value: c) in corners.entries) {
      if ((p - c).distance <= hit) return drag;
    }
    return display.contains(p) ? _Drag.move : _Drag.none;
  }

  MouseCursor _cursorFor(_Drag d) => switch (d) {
    _Drag.move => SystemMouseCursors.move,
    _Drag.topLeft ||
    _Drag.bottomRight => SystemMouseCursors.resizeUpLeftDownRight,
    _Drag.topRight ||
    _Drag.bottomLeft => SystemMouseCursors.resizeUpRightDownLeft,
    _Drag.none => MouseCursor.defer,
  };

  Rect _moveBy(Rect r, Offset delta) {
    final dx = delta.dx.clamp(-r.left, 1 - r.right);
    final dy = delta.dy.clamp(-r.top, 1 - r.bottom);
    return r.shift(Offset(dx, dy));
  }

  /// 拖某个角改大小：对角不动，保持比例，不超出图片
  Rect _resize(Rect r, _Drag corner, Offset pointer) {
    final k = _relativeAspect;
    final anchor = switch (corner) {
      _Drag.topLeft => r.bottomRight,
      _Drag.topRight => r.bottomLeft,
      _Drag.bottomLeft => r.topRight,
      _ => r.topLeft,
    };
    final right = corner == _Drag.topRight || corner == _Drag.bottomRight;
    final down = corner == _Drag.bottomLeft || corner == _Drag.bottomRight;
    // 往哪边拉，那边最多能拉到图片边上
    final maxW = right ? 1 - anchor.dx : anchor.dx;
    final maxH = down ? 1 - anchor.dy : anchor.dy;
    var w = math.max(
      (pointer.dx - anchor.dx).abs(),
      (pointer.dy - anchor.dy).abs() * k,
    );
    w = w.clamp(
      math.min(_minWidth, math.min(maxW, maxH * k)),
      math.min(maxW, maxH * k),
    );
    final h = w / k;
    final left = right ? anchor.dx : anchor.dx - w;
    final top = down ? anchor.dy : anchor.dy - h;
    return Rect.fromLTWH(left, top, w, h);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    const step = 0.01;
    final delta = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowLeft => const Offset(-step, 0),
      LogicalKeyboardKey.arrowRight => const Offset(step, 0),
      LogicalKeyboardKey.arrowUp => const Offset(0, -step),
      LogicalKeyboardKey.arrowDown => const Offset(0, step),
      _ => null,
    };
    if (delta == null) return KeyEventResult.ignored;
    _set(_moveBy(_crop, delta));
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final hit = ControlSizes.of(t.formFactor).cropHandleHit;
    return Focus(
      focusNode: _focus,
      onKeyEvent: _onKey,
      onFocusChange: (f) => setState(
        () => _focusVisible =
            f &&
            FocusManager.instance.highlightMode ==
                FocusHighlightMode.traditional,
      ),
      child: Semantics(
        label: widget.semanticLabel ?? context.l10n.design_cropArea,
        hint: context.l10n.design_cropHint,
        child: LayoutBuilder(
          builder: (context, c) {
            final box = c.biggest;
            final imageRect = _imageRectIn(box);
            final display = _toDisplay(_crop, imageRect);
            Offset toRelative(Offset p) => Offset(
              (p.dx - imageRect.left) / imageRect.width,
              (p.dy - imageRect.top) / imageRect.height,
            );
            return MouseRegion(
              cursor: _cursor,
              onHover: (e) {
                final cursor = _cursorFor(_hit(e.localPosition, display, hit));
                if (cursor != _cursor) setState(() => _cursor = cursor);
              },
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanStart: (d) {
                  _focus.requestFocus();
                  _drag = _hit(d.localPosition, display, hit);
                },
                onPanUpdate: (d) {
                  switch (_drag) {
                    case _Drag.none:
                      return;
                    case _Drag.move:
                      _set(
                        _moveBy(
                          _crop,
                          Offset(
                            d.delta.dx / imageRect.width,
                            d.delta.dy / imageRect.height,
                          ),
                        ),
                      );
                    default:
                      _set(_resize(_crop, _drag, toRelative(d.localPosition)));
                  }
                },
                onPanEnd: (_) => _drag = _Drag.none,
                child: CustomPaint(
                  size: box,
                  painter: _CropPainter(
                    image: widget.image,
                    imageRect: imageRect,
                    crop: display,
                    scrim: t.colors.scrim,
                    line: t.colors.knob,
                    focus: _focusVisible ? t.colors.accentFill : null,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _CropPainter extends CustomPainter {
  const _CropPainter({
    required this.image,
    required this.imageRect,
    required this.crop,
    required this.scrim,
    required this.line,
    required this.focus,
  });

  final ui.Image image;
  final Rect imageRect;
  final Rect crop;
  final Color scrim;
  final Color line;
  final Color? focus;

  @override
  void paint(Canvas canvas, Size size) {
    final src =
        Offset.zero & Size(image.width.toDouble(), image.height.toDouble());
    canvas.drawImageRect(
      image,
      src,
      imageRect,
      Paint()..filterQuality = FilterQuality.medium,
    );
    // 框外变暗
    final outside = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(imageRect)
      ..addRect(crop);
    // 遮罩颜色本身比较淡（给弹窗用的），这里叠两层更明显
    canvas.drawPath(outside, Paint()..color = scrim);
    canvas.drawPath(outside, Paint()..color = scrim);

    // 三分线
    final thirds = Paint()
      ..color = line.withValues(alpha: 0.4)
      ..strokeWidth = 1;
    for (var i = 1; i < 3; i++) {
      final x = crop.left + crop.width * i / 3;
      final y = crop.top + crop.height * i / 3;
      canvas.drawLine(Offset(x, crop.top), Offset(x, crop.bottom), thirds);
      canvas.drawLine(Offset(crop.left, y), Offset(crop.right, y), thirds);
    }

    // 先垫一圈深色描边，图片颜色很浅时白色的边框和角也看得清
    final under = Paint()
      ..color = scrim
      ..style = PaintingStyle.stroke
      ..strokeWidth = ControlSizes.cropHandleThickness + 2
      ..strokeCap = StrokeCap.square;
    canvas.drawRect(crop, under..strokeWidth = ControlSizes.cropBorder + 2);
    under.strokeWidth = ControlSizes.cropHandleThickness + 2;
    _corners(canvas, under);

    // 边框
    canvas.drawRect(
      crop,
      Paint()
        ..color = focus ?? line
        ..style = PaintingStyle.stroke
        ..strokeWidth = ControlSizes.cropBorder,
    );

    // 四个角的 L 形把手
    _corners(
      canvas,
      Paint()
        ..color = line
        ..strokeWidth = ControlSizes.cropHandleThickness
        ..strokeCap = StrokeCap.square,
    );
  }

  void _corners(Canvas canvas, Paint paint) {
    const len = ControlSizes.cropHandleLength;
    for (final (corner, sx, sy) in [
      (crop.topLeft, 1.0, 1.0),
      (crop.topRight, -1.0, 1.0),
      (crop.bottomLeft, 1.0, -1.0),
      (crop.bottomRight, -1.0, -1.0),
    ]) {
      canvas.drawLine(corner, corner + Offset(len * sx, 0), paint);
      canvas.drawLine(corner, corner + Offset(0, len * sy), paint);
    }
  }

  @override
  bool shouldRepaint(_CropPainter old) =>
      old.image != image ||
      old.imageRect != imageRect ||
      old.crop != crop ||
      old.scrim != scrim ||
      old.line != line ||
      old.focus != focus;
}
