import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/modules/music/domain/playlist_order.dart';

void main() {
  test('两边都有歌：取中间；只有一边：往外加减 1；空歌单：1', () {
    expect(positionBetween(1, 2), 1.5);
    expect(positionBetween(null, 3), 2);
    expect(positionBetween(3, null), 4);
    expect(positionBetween(null, null), 1);
  });

  test('反复插到同一个地方，放不下时返回 null（要重新编号）', () {
    double before = 1;
    const after = 2.0;
    var n = 0;
    double? p;
    while ((p = positionBetween(before, after)) != null) {
      before = p!;
      n++;
    }
    expect(n, greaterThan(20)); // 小数位够插很多次
    expect(renumbered(3), [1, 2, 3]);
  });

  test('挪位置：下标和 onReorderItem 一样（先拿走再插进去）', () {
    const pos = [1.0, 2.0, 3.0, 4.0];
    expect(movedPosition(pos, 0, 3), 5); // 第一首挪到最后
    expect(movedPosition(pos, 3, 0), 0); // 最后一首挪到最前
    expect(movedPosition(pos, 0, 1), 2.5); // 第一首挪到第二首后面
    expect(movedPosition(pos, 3, 1), 1.5); // 最后一首挪到第一首后面
  });
}
