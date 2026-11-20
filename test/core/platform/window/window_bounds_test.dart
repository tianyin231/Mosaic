import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/core/platform/window/window_bounds.dart';

void main() {
  test('保存和读取', () {
    const bounds = WindowBounds(
      Rect.fromLTWH(100, 80, 1200, 800),
      maximized: true,
    );
    expect(bounds.encode(), ['100', '80', '1200', '800', '1']);
    expect(WindowBounds.decode(bounds.encode()), bounds);
  });

  test('保存的数据格式不对时当作没保存过', () {
    expect(WindowBounds.decode(null), isNull);
    expect(WindowBounds.decode(['1', '2', '3']), isNull);
    expect(WindowBounds.decode(['a', '2', '3', '4', '0']), isNull);
    expect(WindowBounds.decode(['0', '0', '0', '600', '0']), isNull);
  });

  group('上次的位置还能不能用', () {
    const main = Rect.fromLTWH(0, 0, 1920, 1040);
    const external = Rect.fromLTWH(1920, 0, 2560, 1400);

    test('在屏幕里：原样恢复', () {
      const saved = Rect.fromLTWH(100, 100, 1200, 800);
      expect(WindowBounds.fitToScreens(saved, [main]), saved);
    });

    test('上次在外接显示器上，这次没接：不能用', () {
      const saved = Rect.fromLTWH(2200, 200, 1200, 800);
      expect(WindowBounds.fitToScreens(saved, [main]), isNull);
      expect(WindowBounds.fitToScreens(saved, [main, external]), saved);
    });

    test('标题栏几乎全在屏幕外（只露出一点点）：不能用', () {
      const saved = Rect.fromLTWH(1880, 100, 1200, 800);
      expect(WindowBounds.fitToScreens(saved, [main]), isNull);
    });

    test('标题栏跑到屏幕上面去了：不能用', () {
      const saved = Rect.fromLTWH(100, -500, 1200, 800);
      expect(WindowBounds.fitToScreens(saved, [main]), isNull);
    });

    test('比屏幕还大：缩小到屏幕大小', () {
      const saved = Rect.fromLTWH(0, 0, 3000, 2000);
      final fitted = WindowBounds.fitToScreens(saved, [main])!;
      expect(fitted.size, main.size);
    });
  });
}
