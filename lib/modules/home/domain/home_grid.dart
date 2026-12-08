/// 首页网格的排布（纯逻辑，不依赖 Flutter）。
///
/// 规则（docs/modules/home.md 第 3 节）：
/// - 按顺序一行一行地放；每个小组件占 [spans] 里的列数（超过 [columns] 时按 [columns] 算）
/// - 当前这行放不下下一个时，先往后找能塞进剩下空位的（比如宽的放不下，把后面窄的挪上来），
///   都塞不下就换行。这样尽量不留空，同时大体保持原来的顺序
/// - 换行后这一行还有空列、行里有宽的：把空出来的列给这一行最后一个宽的，占满整行
///   （UI-2：三列时两个宽的各占一行，以前每行右边空一列，看着整页靠左）。只有窄的那一行照样留空
library;

/// 一行里的一个格子：第几个小组件、占几列
typedef HomeGridCell = ({int index, int span});

List<List<HomeGridCell>> layoutHomeGrid(List<int> spans, int columns) {
  assert(columns > 0);
  final pending = [for (var i = 0; i < spans.length; i++) i];
  final rows = <List<HomeGridCell>>[];
  while (pending.isNotEmpty) {
    final row = <HomeGridCell>[];
    var left = columns;
    var i = 0;
    while (i < pending.length && left > 0) {
      final index = pending[i];
      final span = spans[index].clamp(1, columns);
      if (span <= left) {
        row.add((index: index, span: span));
        left -= span;
        pending.removeAt(i);
      } else {
        i++;
      }
    }
    final wide = row.lastIndexWhere((c) => spans[c.index] > 1);
    if (left > 0 && wide >= 0) {
      final c = row[wide];
      row[wide] = (index: c.index, span: c.span + left);
    }
    rows.add(row);
  }
  return rows;
}
