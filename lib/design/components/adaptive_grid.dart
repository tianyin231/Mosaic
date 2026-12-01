import 'package:flutter/widgets.dart';

import 'package:mosaic/design/components/equal_height_row.dart';

/// 自动分列的网格：每格至少 [minItemWidth] 宽，能放几列放几列，一行里等高。
///
/// 不滚动、一次全画出来，适合几十个以内。很长的列表用 `GridView.builder`
class AdaptiveGrid extends StatelessWidget {
  const AdaptiveGrid({
    super.key,
    required this.minItemWidth,
    required this.gap,
    required this.children,
  });

  final double minItemWidth;
  final double gap;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = columnsFor(constraints.maxWidth, minItemWidth, gap);
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i += columns) ...[
            if (i > 0) SizedBox(height: gap),
            EqualHeightRow(
              columns: columns,
              gap: gap,
              spans: [
                for (var j = i; j < i + columns && j < children.length; j++) 1,
              ],
              children: [
                for (var j = i; j < i + columns && j < children.length; j++)
                  children[j],
              ],
            ),
          ],
        ],
      );
    },
  );

  /// 这么宽能放几列，至少一列。宽度不限时（横着滚动的里面）只排一列
  static int columnsFor(double width, double minItemWidth, double gap) {
    if (!width.isFinite || minItemWidth <= 0) return 1;
    final n = ((width + gap) / (minItemWidth + gap)).floor();
    return n < 1 ? 1 : n;
  }
}
