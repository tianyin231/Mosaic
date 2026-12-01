import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// 一行等高的格子：按 [spans] 分列宽（总共 [columns] 列，列之间 [gap]），
/// 每个格子的高度 = 这一行最高的那个。
///
/// 不用 IntrinsicHeight：小组件里用了 LayoutBuilder 时 IntrinsicHeight 会报错。
/// 这里先按「高度不限」量一遍，再按最高的那个高度重新排一遍。
class EqualHeightRow extends MultiChildRenderObjectWidget {
  const EqualHeightRow({
    super.key,
    required this.spans,
    required this.columns,
    required this.gap,
    required super.children,
  }) : assert(spans.length == children.length);

  final List<int> spans;
  final int columns;
  final double gap;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderEqualHeightRow(spans: spans, columns: columns, gap: gap);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderEqualHeightRow renderObject,
  ) {
    renderObject
      ..spans = spans
      ..columns = columns
      ..gap = gap;
  }
}

class _CellParentData extends ContainerBoxParentData<RenderBox> {}

/// [EqualHeightRow] 的排版：先按高度不限量一遍，再按最高的重新排。
class RenderEqualHeightRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _CellParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _CellParentData> {
  RenderEqualHeightRow({
    required List<int> spans,
    required int columns,
    required double gap,
  }) : _spans = spans, // ignore: prefer_initializing_formals
       _columns = columns, // ignore: prefer_initializing_formals
       _gap = gap; // ignore: prefer_initializing_formals

  List<int> _spans;
  set spans(List<int> v) {
    _spans = v;
    markNeedsLayout();
  }

  int _columns;
  set columns(int v) {
    if (v == _columns) return;
    _columns = v;
    markNeedsLayout();
  }

  double _gap;
  set gap(double v) {
    if (v == _gap) return;
    _gap = v;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _CellParentData) {
      child.parentData = _CellParentData();
    }
  }

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    final column = (width - _gap * (_columns - 1)) / _columns;
    double widthOf(int span) => column * span + _gap * (span - 1);

    // 第一遍：高度不限，量出最高的
    var height = 0.0;
    var child = firstChild;
    var i = 0;
    while (child != null) {
      child.layout(
        BoxConstraints.tightFor(width: widthOf(_spans[i])),
        parentUsesSize: true,
      );
      height = math.max(height, child.size.height);
      child = childAfter(child);
      i++;
    }
    // 第二遍：都拉到一样高，从左往右摆
    var x = 0.0;
    child = firstChild;
    i = 0;
    while (child != null) {
      final w = widthOf(_spans[i]);
      // 高度给「至少这么高」而不是定死：定死的话格子会变成独立排版的边界，
      // 以后内容变高（比如开始放歌）时这一行不会重新量
      child.layout(
        BoxConstraints(
          minWidth: w,
          maxWidth: w,
          minHeight: height,
          maxHeight: double.infinity,
        ),
        parentUsesSize: true,
      );
      (child.parentData! as _CellParentData).offset = Offset(x, 0);
      x += w + _gap;
      child = childAfter(child);
      i++;
    }
    size = constraints.constrain(Size(width, height));
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
