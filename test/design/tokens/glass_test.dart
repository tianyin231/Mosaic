import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/design/tokens/glass.dart';

void main() {
  test('默认强度 60：模糊 18，各种浮层的不透明度（DESIGN.md 7.2）', () {
    final g = AppGlass.resolve(brightness: Brightness.light, strength: 60);
    expect(g.blurSigma, 18);
    expect(g.blurs, isTrue);
    expect(g.dock.a, closeTo(1 - 0.6 * 0.36, 1e-6));
    expect(g.sidebar.a, closeTo(1 - 0.6 * 0.5, 1e-6));
    expect(g.popover.a, closeTo(1 - 0.6 * 0.22, 1e-6));
  });

  test('强度为 0 时不模糊、全部实色（相当于「降低透明度」）', () {
    final g = AppGlass.resolve(brightness: Brightness.dark, strength: 0);
    expect(g.blurs, isFalse);
    expect(g.dock.a, 1);
    expect(g.sidebar.a, 1);
    expect(g.popover.a, 1);
  });

  test('强度限制在 0–100，模糊半径四舍五入成整数', () {
    expect(
      AppGlass.resolve(brightness: Brightness.light, strength: 500).blurSigma,
      30,
    );
    // 55 × 0.3 = 16.5 → 17（和原型的 Math.round 一致）
    expect(
      AppGlass.resolve(brightness: Brightness.light, strength: 55).blurSigma,
      17,
    );
  });
}
