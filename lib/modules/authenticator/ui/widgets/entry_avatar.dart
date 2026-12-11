import 'package:flutter/widgets.dart';

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';

/// 条目的头像：名字的第一个字（不联网，不取网站图标，模块说明第 2 节），
/// 颜色按名字配（名字色，`AppColors.tagFor`，UI-7）：同一个字开头的 GitHub、Gmail 也分得开。
/// 没有名字时是一把钥匙（强调色）。大小和列表里的小封面一样。
class EntryAvatar extends StatelessWidget {
  const EntryAvatar({super.key, required this.title, this.size});

  /// 显示的名字，null 表示没有
  final String? title;

  /// 直径，默认按列表的大小
  final double? size;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = t.colors;
    final d =
        size ??
        (t.formFactor == FormFactor.mobile
            ? CoverSizes.listMobile
            : CoverSizes.listDesktop);
    final name = title?.trim() ?? '';
    final letter = name.isEmpty ? null : name.characters.first.toUpperCase();
    final tag = name.isEmpty ? null : c.tagFor(name);
    final soft = tag?.soft ?? c.accentSoft;
    final ink = tag?.ink ?? c.accentInk;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: d,
        child: DecoratedBox(
          decoration: BoxDecoration(color: soft, shape: BoxShape.circle),
          child: Center(
            child: letter == null
                ? Icon(AppIcons.key, size: d * 0.5, color: ink)
                : Text(
                    letter,
                    style: t.text.headline.copyWith(
                      color: ink,
                      fontSize: d * 0.45,
                      height: 1,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
