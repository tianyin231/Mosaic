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

  test('只有窄的那一行、是因为后面宽的挤到了下一行：空列给这一行最后一个（UI-4）', () {
    // 两列：「正在播放」（窄）+「最近文件」（宽）→ 窄的占满第一行
    expect(show(layoutHomeGrid([1, 2], 2)), [
      ['0:2'],
      ['1:2'],
    ]);
    // 三列：窄、窄 剩一列放不下宽的 → 第二个窄的放宽
    expect(show(layoutHomeGrid([1, 1, 2, 2], 3)), [
      ['0:1', '1:2'],
      ['2:3'],
      ['3:3'],
    ]);
  });

  test('三列：窄 + 宽 并排，不用放宽（UI-4）', () {
    expect(show(layoutHomeGrid([1, 2], 3)), [
      ['0:1', '1:2'],
    ]);
  });

  test('最后一行只剩窄的、后面没有了：空着的列照样空着', () {
    expect(show(layoutHomeGrid([2, 1, 1, 1], 3)), [
      ['0:2', '1:1'],
      ['2:1', '3:1'],
    ]);
    expect(show(layoutHomeGrid([1], 3)), [
      ['0:1'],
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
