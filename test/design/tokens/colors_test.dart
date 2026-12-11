import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/design/tokens/accent_presets.dart';
import 'package:mosaic/design/tokens/color_math.dart';
import 'package:mosaic/design/tokens/colors.dart';

/// 颜色转成 8 位十六进制（AARRGGBB），失败时的提示更好读。
String hex(Color c) => c.toARGB32().toRadixString(16).padLeft(8, '0');

/// 用 P1-1 原型的 JS 代码算出来的结果：强调色 → [底色, 按钮底色, 按钮文字, 当文字用的颜色]。
/// 用户在原型里确认过这些颜色，App 必须算出一模一样的值。
const _light = <AccentPreset, List<String>>{
  AccentPreset.blue: ['0a7aff', '0970eb', 'ffffff', '0970eb'],
  AccentPreset.indigo: ['5856d6', '5856d6', 'ffffff', '5856d6'],
  AccentPreset.purple: ['a259ff', '894bd8', 'ffffff', '894bd8'],
  AccentPreset.pink: ['ff4f8b', 'c73e6d', 'ffffff', 'c73e6d'],
  AccentPreset.red: ['ff453a', 'd83a31', 'ffffff', 'd83a31'],
  AccentPreset.orange: ['ff8a00', 'ff8a00', '1c1c1e', 'a85b00'],
  AccentPreset.yellow: ['ffc400', 'ffc400', '1c1c1e', '8f6e00'],
  AccentPreset.green: ['30c25a', '30c25a', '1c1c1e', '1f803b'],
  AccentPreset.teal: ['20b2c8', '20b2c8', '1c1c1e', '17808f'],
  AccentPreset.graphite: ['8e8e93', '6f6f72', 'ffffff', '6f6f72'],
};

const _dark = <AccentPreset, List<String>>{
  AccentPreset.blue: ['278aff', '2175d8', 'ffffff', '278aff'],
  AccentPreset.indigo: ['6c6adb', '6362c9', 'ffffff', '8381e1'],
  AccentPreset.purple: ['ad6dff', '8655c7', 'ffffff', 'ad6dff'],
  AccentPreset.pink: ['ff6499', 'ff6499', '1c1c1e', 'ff6499'],
  AccentPreset.red: ['ff5b52', 'c7473f', 'ffffff', 'ff5b52'],
  AccentPreset.orange: ['ff981f', 'ff981f', '1c1c1e', 'ff981f'],
  AccentPreset.yellow: ['ffcb1f', 'ffcb1f', '1c1c1e', 'ffcb1f'],
  AccentPreset.green: ['49c96e', '49c96e', '1c1c1e', '49c96e'],
  AccentPreset.teal: ['3bbbcf', '3bbbcf', '1c1c1e', '3bbbcf'],
  AccentPreset.graphite: ['9c9ca0', '9c9ca0', '1c1c1e', '9c9ca0'],
};

void main() {
  for (final (brightness, expected) in [
    (Brightness.light, _light),
    (Brightness.dark, _dark),
  ]) {
    group('${brightness.name} 模式的强调色和原型一致', () {
      for (final preset in AccentPreset.values) {
        test(preset.name, () {
          final c = AppColors.resolve(
            brightness: brightness,
            accent: preset.color,
          );
          final e = expected[preset]!;
          expect(hex(c.accent), 'ff${e[0]}', reason: '底色');
          expect(hex(c.accentFill), 'ff${e[1]}', reason: '按钮底色');
          expect(hex(c.onAccent), 'ff${e[2]}', reason: '按钮文字');
          expect(hex(c.accentInk), 'ff${e[3]}', reason: '当文字用的颜色');

          // 不管哪种强调色，按钮文字和强调色文字的对比度都要达标
          expect(
            ColorMath.contrast(c.onAccent, c.accentFill),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            ColorMath.contrast(c.accentInk, c.bgSurface),
            greaterThanOrEqualTo(4.5),
          );
        });
      }
    });
  }

  test('强调色带透明度时按不透明处理', () {
    final c = AppColors.resolve(
      brightness: Brightness.light,
      accent: const Color(0x800A7AFF),
    );
    expect(hex(c.accent), 'ff0a7aff');
  });

  test('accentSoft 是强调色的 12%（浅色）/ 22%（深色）', () {
    final light = AppColors.resolve(
      brightness: Brightness.light,
      accent: AccentPreset.blue.color,
    );
    final dark = AppColors.resolve(
      brightness: Brightness.dark,
      accent: AccentPreset.blue.color,
    );
    expect(light.accentSoft.a, closeTo(0.12, 1e-6));
    expect(dark.accentSoft.a, closeTo(0.22, 1e-6));
    expect(dark.accentSoft.withValues(alpha: 1), dark.accent);
  });

  group('透明度（DESIGN.md 7.2）', () {
    AppColors resolve(double transparency) => AppColors.resolve(
      brightness: Brightness.light,
      accent: AccentPreset.blue.color,
      transparency: transparency,
    );

    test('透明度为 0 时，内容区和卡片都是实色', () {
      final c = resolve(0);
      expect(c.content, c.bgBase);
      expect(c.card, c.bgSurface);
    });

    test('内容区 = 1 − 透明度，卡片 = 1 − 透明度 × 0.25', () {
      final c = resolve(0.3);
      expect(c.content.a, closeTo(0.7, 1e-6));
      expect(c.card.a, closeTo(0.925, 1e-6));
    });

    test('透明度最多 90%', () {
      expect(resolve(1).content.a, closeTo(0.1, 1e-6));
      expect(resolve(-1).content.a, closeTo(1, 1e-6));
    });
  });

  test('lerp 两端分别等于起点和终点', () {
    final a = AppColors.resolve(
      brightness: Brightness.light,
      accent: AccentPreset.blue.color,
    );
    final b = AppColors.resolve(
      brightness: Brightness.dark,
      accent: AccentPreset.green.color,
    );
    expect(AppColors.lerp(a, b, 0).bgBase, a.bgBase);
    expect(AppColors.lerp(a, b, 1).accentInk, b.accentInk);
    expect(AppColors.lerp(a, b, 1).tags, b.tags);
  });

  group('名字色（UI-7）', () {
    test('浅色、深色下每一种的字放在底色上都看得清（对比度 ≥ 4.5）', () {
      for (final brightness in Brightness.values) {
        final c = AppColors.resolve(
          brightness: brightness,
          accent: AccentPreset.blue.color,
        );
        expect(c.tags, hasLength(AppColors.tagHues.length));
        for (final tag in c.tags) {
          final under = Color.alphaBlend(tag.soft, c.bgSurface);
          expect(
            ColorMath.contrast(tag.ink, under),
            greaterThanOrEqualTo(4.5),
            reason: '${brightness.name} ${hex(tag.ink)}',
          );
        }
      }
    });

    test('同一个名字永远是同一种（大小写、前后空格不算）；每次运行都一样', () {
      final c = AppColors.resolve(
        brightness: Brightness.light,
        accent: AccentPreset.blue.color,
      );
      expect(c.tagFor('GitHub'), c.tagFor(' github '));
      // 自己算的 FNV-1a，不随 Dart 版本、每次运行变：钉住几个值
      expect(
        [
          for (final n in ['GitHub', 'Gmail', '微信', 'AWS', 'Steam'])
            AppColors.tagIndexOf(n, 8),
        ],
        [2, 5, 0, 6, 3],
      );
    });

    test('常见的名字分得开：16 个里至少用上 6 种', () {
      const names = [
        'GitHub', 'Gmail', '微信', '支付宝', 'AWS', 'Steam', '家里的 NAS', //
        '哔哩哔哩', 'V2EX', 'Google', 'Apple', 'Microsoft', 'QQ', '淘宝', //
        '京东', '旧邮箱',
      ];
      final used = {for (final n in names) AppColors.tagIndexOf(n, 8)};
      expect(used.length, greaterThanOrEqualTo(6));
    });
  });
}
