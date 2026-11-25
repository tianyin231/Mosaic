/// 歌单里歌的顺序（P2-12，docs/modules/music.md 第 5 节）。
///
/// 每首歌有一个小数 `position`，按它从小到大排。插到两首之间时取中间值，不用改其他行
/// （以后同步时，两台设备各自挪了不同的歌也不容易冲突）。
library;

/// 两个位置挨得太近（反复插在同一个地方，小数位不够用了）时，整个歌单重新编号
const double _minGap = 1e-9;

/// 插在 [before] 和 [after] 之间的位置（null 表示那一边没有歌：最前面或最后面）。
///
/// 两边挨得太近、放不下时返回 null，这时要用 [renumbered] 把整个歌单重新编号。
double? positionBetween(double? before, double? after) {
  if (before == null && after == null) return 1;
  if (before == null) return after! - 1;
  if (after == null) return before + 1;
  if (after - before < _minGap) return null;
  final mid = before + (after - before) / 2;
  // 浮点数精度不够时中间值可能等于某一边
  if (!(mid > before && mid < after)) return null;
  return mid;
}

/// 重新编号：第 i 首（从 0 开始）的位置是 i + 1
List<double> renumbered(int count) => [for (var i = 0; i < count; i++) i + 1.0];

/// 把 [positions]（已经排好序）里的第 [from] 首挪到第 [to] 个位置时，它的新位置。
///
/// [to] 是「先拿走这一首、再插进去」的下标（和 `onReorderItem` 一样）。
/// 放不下时返回 null（要重新编号，见 [positionBetween]）。
double? movedPosition(List<double> positions, int from, int to) {
  final rest = [...positions]..removeAt(from);
  final before = to > 0 ? rest[to - 1] : null;
  final after = to < rest.length ? rest[to] : null;
  return positionBetween(before, after);
}
