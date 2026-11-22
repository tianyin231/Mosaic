import 'dart:io';

import 'package:flutter/widgets.dart';

import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';

/// 封面：按显示尺寸解码（不按原图大小，省内存、滚动快）；没有封面或读不出来时显示音符。
///
/// [circle] 为 true 时是圆形（艺人头像）。
class TrackCover extends StatelessWidget {
  const TrackCover({
    super.key,
    required this.file,
    required this.size,
    this.radius,
    this.circle = false,
    this.shadow = false,
  });

  final File? file;
  final double size;

  /// 圆角，默认 xs（列表里的小封面）
  final double? radius;
  final bool circle;

  /// 专辑页的大封面带阴影
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final placeholder = Container(
      width: size,
      height: size,
      color: t.colors.fillStrong,
      alignment: Alignment.center,
      child: Icon(
        circle ? AppIcons.user : AppIcons.musicNotes,
        size: size * 0.42,
        color: t.colors.textTertiary,
      ),
    );
    final f = file;
    final px = (size * MediaQuery.devicePixelRatioOf(context)).round();
    final image = f == null
        ? placeholder
        : Image.file(
            f,
            width: size,
            height: size,
            cacheWidth: px,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => placeholder,
          );
    final r = BorderRadius.circular(circle ? size / 2 : radius ?? t.radii.xs);
    final clipped = ClipRRect(borderRadius: r, child: image);
    if (!shadow) return clipped;
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: r, boxShadow: t.shadows.floating),
      child: clipped,
    );
  }
}
