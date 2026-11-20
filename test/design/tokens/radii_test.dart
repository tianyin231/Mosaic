import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/design/tokens/radii.dart';

void main() {
  test('默认比例下就是 DESIGN.md 第 5 节的值', () {
    final r = AppRadii.scaled(1);
    expect(
      [r.xs, r.sm, r.md, r.lg, r.xl, r.window, r.segmentThumb],
      [4, 7, 10, 14, 20, 12, 5],
    );
  });

  test('按比例缩放，保留一位小数', () {
    final r = AppRadii.scaled(1.3);
    expect(r.sm, 9.1);
    expect(r.lg, 18.2);
    // 7 × 1.3 − 2 = 7.1
    expect(r.segmentThumb, 7.1);
  });

  test('比例限制在 50%–160%，选中块的圆角最小为 2', () {
    final small = AppRadii.scaled(0.1);
    expect(small.scale, AppRadii.minScale);
    expect(small.xs, 2);
    // 7 × 0.5 − 2 = 1.5，小于 2 时取 2
    expect(small.segmentThumb, 2);
    expect(AppRadii.scaled(9).scale, AppRadii.maxScale);
  });

  test('嵌套圆角 = 外层 − 内边距，最小为 0', () {
    expect(AppRadii.nested(20, 8), 12);
    expect(AppRadii.nested(10, 18), 0);
  });
}
