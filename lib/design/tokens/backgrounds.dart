import 'dart:ui';

import 'package:flutter/foundation.dart';

/// 背景图的选择（DESIGN.md 7.2）。枚举名会用来保存设置，定下来就不要改。
enum AppBackground {
  /// 没有背景图
  none,

  /// 预设「极光」
  aurora,

  /// 预设「暮色」
  dusk,

  /// 用户自己选的图片（存在 `<应用数据目录>/shell/background.png`）
  custom,
}

/// 背景图的设置范围，以及两张预设背景怎么画。
///
/// 预设先用渐变画（和 P1-1 原型一样，不占安装包体积），以后要不要换成真正的图片再说。
abstract final class AppBackgrounds {
  /// 背景图模糊：0–40，默认 16（DESIGN.md 7.2）
  static const double minBlur = 0;
  static const double maxBlur = 40;
  static const double defaultBlur = 16;

  /// 预设背景画出来的尺寸（之后和用户的图片一样缩放、模糊）
  static const Size presetSize = Size(1600, 1000);

  /// 用户的图片缩小到最长边不超过这个值（DESIGN.md 7.2）
  static const int maxImageSide = 1600;

  /// 把预设背景画满 [size]。[background] 只能是 [AppBackground.aurora] 或 [AppBackground.dusk]。
  static void paintPreset(
    Canvas canvas,
    Size size,
    AppBackground background, {
    required bool dark,
  }) {
    final spec = _presets[(background, dark)];
    if (spec == null) {
      throw ArgumentError.value(background, 'background', '不是预设背景');
    }
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = spec.base);
    // CSS 里写在前面的渐变在上面，所以倒着画
    for (final blob in spec.blobs.reversed) {
      final transform = Float64List.fromList([
        blob.radius.width * size.width, 0, 0, 0, //
        0, blob.radius.height * size.height, 0, 0, //
        0, 0, 1, 0, //
        blob.center.dx * size.width, blob.center.dy * size.height, 0, 1, //
      ]);
      canvas.drawRect(
        rect,
        Paint()
          ..shader = Gradient.radial(
            Offset.zero,
            1,
            [blob.color, blob.color.withValues(alpha: 0)],
            const [0, 0.7],
            TileMode.clamp,
            transform,
          ),
      );
    }
  }

  // 数值来自原型（CSS 的 radial-gradient：椭圆半径是宽高的百分比，颜色在半径的 70% 处变透明）
  static const Map<(AppBackground, bool), _Preset> _presets = {
    (AppBackground.aurora, false): _Preset(Color(0xFFE8F0FF), [
      _Blob(Offset(0.18, 0.22), Size(0.6, 0.7), Color(0xE65EEAD4)),
      _Blob(Offset(0.82, 0.28), Size(0.55, 0.65), Color(0xE6A78BFA)),
      _Blob(Offset(0.5, 1), Size(0.7, 0.8), Color(0xD960A5FA)),
    ]),
    (AppBackground.aurora, true): _Preset(Color(0xFF0B1220), [
      _Blob(Offset(0.18, 0.22), Size(0.6, 0.7), Color(0x8C2DD4BF)),
      _Blob(Offset(0.82, 0.28), Size(0.55, 0.65), Color(0x998B5CF6)),
      _Blob(Offset(0.5, 1), Size(0.7, 0.8), Color(0x8C3B82F6)),
    ]),
    (AppBackground.dusk, false): _Preset(Color(0xFFFFF1E6), [
      _Blob(Offset(0.2, 0.25), Size(0.6, 0.7), Color(0xF2FDBA74)),
      _Blob(Offset(0.8, 0.2), Size(0.55, 0.65), Color(0xD9F472B6)),
      _Blob(Offset(0.55, 1), Size(0.75, 0.85), Color(0xD9A78BFA)),
    ]),
    (AppBackground.dusk, true): _Preset(Color(0xFF1A0F1F), [
      _Blob(Offset(0.2, 0.25), Size(0.6, 0.7), Color(0x8CFB923C)),
      _Blob(Offset(0.8, 0.2), Size(0.55, 0.65), Color(0x80EC4899)),
      _Blob(Offset(0.55, 1), Size(0.75, 0.85), Color(0x997C3AED)),
    ]),
  };
}

@immutable
class _Preset {
  const _Preset(this.base, this.blobs);
  final Color base;
  final List<_Blob> blobs;
}

/// 一团径向渐变：中心和半径都是相对宽高的比例
@immutable
class _Blob {
  const _Blob(this.center, this.radius, this.color);
  final Offset center;
  final Size radius;
  final Color color;
}
