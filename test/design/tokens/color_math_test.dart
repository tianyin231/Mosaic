import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/design/tokens/color_math.dart';

void main() {
  test('亮度和对比度符合 WCAG 的定义', () {
    expect(ColorMath.luminance(ColorMath.white), closeTo(1, 1e-9));
    expect(ColorMath.luminance(ColorMath.black), closeTo(0, 1e-9));
    expect(
      ColorMath.contrast(ColorMath.white, ColorMath.black),
      closeTo(21, 1e-9),
    );
    // 对比度和顺序无关
    const a = Color(0xFF0A7AFF);
    expect(
      ColorMath.contrast(a, ColorMath.white),
      ColorMath.contrast(ColorMath.white, a),
    );
    // 默认的蓝色和白字对比度不到 4.5，所以按钮底色要压暗（DESIGN.md 第 2 节）
    expect(ColorMath.contrast(ColorMath.white, a), lessThan(4.5));
  });

  test('mix 逐通道混合并四舍五入，结果不透明', () {
    final mixed = ColorMath.mix(
      const Color(0x80000000),
      const Color(0xFFFFFFFF),
      0.5,
    );
    // 0 + 255 × 0.5 = 127.5 → 128（0x80）
    expect(mixed.toARGB32(), 0xFF808080);
    expect(
      ColorMath.mix(const Color(0xFF0A7AFF), ColorMath.white, 0).toARGB32(),
      0xFF0A7AFF,
    );
  });

  test('towards 推到目标对比度为止，本来就够的话原样返回', () {
    const blue = Color(0xFF0A7AFF);
    final darker = ColorMath.towards(
      blue,
      ColorMath.white,
      4.5,
      ColorMath.black,
    );
    expect(
      ColorMath.contrast(darker, ColorMath.white),
      greaterThanOrEqualTo(4.5),
    );
    // 和原型算出来的一样
    expect(darker.toARGB32(), 0xFF0970EB);

    expect(
      ColorMath.towards(ColorMath.black, ColorMath.white, 4.5, ColorMath.black),
      ColorMath.black,
    );
  });
}
