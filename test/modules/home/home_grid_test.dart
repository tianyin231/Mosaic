import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/modules/home/domain/home_grid.dart';

/// 把结果写成好读的样子：每行是 [第几个:占几列, ...]
List<List<String>> show(List<List<HomeGridCell>> rows) => [
  for (final row in rows) [for (final c in row) '${c.index}:${c.span}'],
];

void main() {
  test('三列：宽、窄、窄、宽 → 第一行宽 + 窄，第二行窄 + 宽', () {
    expect(show(layoutHomeGrid([2, 1, 1, 2], 3)), [
      ['0:2', '1:1'],
      ['2:1', '3:2'],
    ]);
  });

  test('放不下宽的时，把后面窄的挪上来填空', () {
    // 窄、窄、宽、窄：第一行剩 1 列放不下宽的，把最后一个窄的挪上来
    expect(show(layoutHomeGrid([1, 1, 2, 1], 3)), [
      ['0:1', '1:1', '3:1'],
      ['2:3'],
    ]);
  });

  test('后面没有能填的就换行；行里有宽的，宽的放宽占满这一行（UI-2）', () {
    expect(show(layoutHomeGrid([2, 2], 3)), [
      ['0:3'],
      ['1:3'],
    ]);
    // 宽的不在最后：也是给宽的
    expect(show(layoutHomeGrid([2, 1, 2, 2], 4)), [
      ['0:3', '1:1'],
      ['2:2', '3:2'],
    ]);
  });

  test('只有窄的那一行，空着的列照样空着', () {
    expect(show(layoutHomeGrid([1, 1, 2, 2], 3)), [
      ['0:1', '1:1'],
      ['2:3'],
      ['3:3'],
    ]);
  });

  test('只有一列时，宽的也只占一列（占满一行）', () {
    expect(show(layoutHomeGrid([2, 1, 2], 1)), [
      ['0:1'],
      ['1:1'],
      ['2:1'],
    ]);
  });

  test('两列：宽的占满一行', () {
    expect(show(layoutHomeGrid([1, 2, 1], 2)), [
      ['0:1', '2:1'],
      ['1:2'],
    ]);
  });

  test('没有小组件', () {
    expect(layoutHomeGrid([], 3), isEmpty);
  });
}
