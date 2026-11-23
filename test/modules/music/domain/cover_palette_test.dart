import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/modules/music/domain/cover_palette.dart';

/// 一张「图」：按顺序放 [counts] 个对应颜色的像素
Uint8List pixels(Map<int, int> counts, {int alpha = 255}) {
  final out = <int>[];
  counts.forEach((color, n) {
    for (var i = 0; i < n; i++) {
      out.addAll([color >> 16 & 0xFF, color >> 8 & 0xFF, color & 0xFF, alpha]);
    }
  });
  return Uint8List.fromList(out);
}

void main() {
  group('主色', () {
    test('按出现多少排，鲜艳的优先；相近的颜色算一种', () {
      final colors = dominantColors(
        pixels({
          0xFF2050C0: 500, // 蓝，最多
          0xFF2152C2: 300, // 和蓝几乎一样
          0xFFE04020: 200, // 红
          0xFF808080: 260, // 灰：比红多，但不鲜艳
          0xFF30A040: 150, // 绿
        }),
      );
      expect(colors, hasLength(3));
      expect(colors[0] >> 16 & 0xFF, closeTo(0x20, 2));
      expect(colors[0] & 0xFF, closeTo(0xC0, 2));
      expect(colors[1], 0xFFE04020);
      expect(colors.contains(0xFF2152C2), isFalse);
    });

    test('颜色太单一时用深浅变化补齐', () {
      final colors = dominantColors(pixels({0xFF806040: 100}));
      expect(colors, hasLength(3));
      expect(colors.toSet(), hasLength(3));
      expect(colors.first, 0xFF806040);
    });

    test('透明的像素不算；什么都没有时返回空', () {
      expect(dominantColors(pixels({0xFFFF0000: 50}, alpha: 0)), isEmpty);
      expect(dominantColors(Uint8List(0)), isEmpty);
    });
  });

  group('白字对比度', () {
    test('亮度和对比度（WCAG）', () {
      expect(relativeLuminance(0xFFFFFFFF), closeTo(1, 1e-9));
      expect(relativeLuminance(0xFF000000), 0);
      expect(contrastWithWhite(0xFF000000), closeTo(21, 1e-9));
      expect(contrastWithWhite(0xFF767676), closeTo(4.54, 0.01));
    });

    test('深色封面只要最低的遮罩；浅色封面遮罩加深到对比度够 4.5', () {
      expect(scrimOpacityFor([0xFF101820, 0xFF203040]), 0.25);
      for (final colors in [
        [0xFFFFFFFF],
        [0xFFFFE070, 0xFF80E0FF, 0xFFFF80C0],
        [0xFF40FF40],
      ]) {
        final a = scrimOpacityFor(colors);
        expect(a, greaterThan(0.25));
        // 每个颜色压暗后都够；三个颜色混在一起最亮的情况也够
        int top(int shift) => colors
            .map((c) => c >> shift & 0xFF)
            .reduce((x, y) => x > y ? x : y);
        final brightest = 0xFF000000 | top(16) << 16 | top(8) << 8 | top(0);
        for (final c in [...colors, brightest]) {
          final r = ((c >> 16 & 0xFF) * (1 - a)).round();
          final g = ((c >> 8 & 0xFF) * (1 - a)).round();
          final b = ((c & 0xFF) * (1 - a)).round();
          expect(
            contrastWithWhite(0xFF000000 | r << 16 | g << 8 | b),
            greaterThanOrEqualTo(4.5),
          );
        }
      }
    });
  });
}
