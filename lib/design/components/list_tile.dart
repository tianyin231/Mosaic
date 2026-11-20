import 'package:flutter/widgets.dart';

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/pressable.dart';
import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';

/// 列表里的一行：左边图标、中间标题和副标题、右边附加内容（开关、箭头、数字……）。
///
/// - 行高跟着「界面密度」走：电脑 42 / 34，手机 60 / 52
/// - 有 [onTap] 时可以点：悬停变浅灰、按下变深一点；选中时用 accentSoft 底色
/// - 没有 [onTap] 时只是展示（比如右边放了一个开关，点开关就行）
class AppListTile extends StatelessWidget {
  const AppListTile({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.leading,
    this.trailing,
    this.onTap,
    this.onLongPress,
    this.selected = false,
    this.enabled = true,
  });

  final String title;
  final String? subtitle;

  /// 左边的图标（会按选中状态自动配色）。要放别的东西（封面、头像）用 [leading]
  final IconData? icon;
  final Widget? leading;

  /// 右边的内容
  final Widget? trailing;

  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool selected;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    if (onTap == null && onLongPress == null) {
      return DisabledFade(
        disabled: !enabled,
        child: _content(context, const <WidgetState>{}),
      );
    }
    return Pressable(
      onPressed: enabled ? (onTap ?? () {}) : null,
      onLongPress: enabled ? onLongPress : null,
      pressScale: null,
      selected: selected,
      builder: (context, states) => DisabledFade(
        disabled: states.contains(WidgetState.disabled),
        child: _content(context, states),
      ),
    );
  }

  Widget _content(BuildContext context, Set<WidgetState> states) {
    final t = context.tokens;
    final c = t.colors;
    final mobile = t.formFactor == FormFactor.mobile;
    final bg = selected
        ? c.accentSoft
        : states.contains(WidgetState.pressed)
        ? c.fillStrong
        : states.contains(WidgetState.hovered)
        ? c.fill
        : const Color(0x00000000);
    final iconColor = selected ? c.accentInk : c.textSecondary;

    return FocusRing(
      visible: states.contains(WidgetState.focused),
      radius: t.radii.md,
      child: AnimatedSurface(
        stateKey: (states.key, selected),
        radius: t.radii.md,
        color: bg,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: mobile
                ? t.density.mobileListRow
                : t.density.desktopListRow,
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: mobile ? AppSpacing.lg : AppSpacing.md,
              vertical: AppSpacing.xs,
            ),
            child: Row(
              children: [
                if (leading != null || icon != null) ...[
                  leading ??
                      Icon(
                        icon,
                        size: mobile
                            ? AppIconSizes.mobileNav
                            : AppIconSizes.list,
                        color: iconColor,
                      ),
                  SizedBox(width: mobile ? AppSpacing.md : AppSpacing.sm),
                ],
                Expanded(child: _texts(t)),
                if (trailing != null) ...[
                  const SizedBox(width: AppSpacing.sm),
                  DefaultTextStyle.merge(
                    style: t.text.callout.copyWith(color: c.textSecondary),
                    child: IconTheme.merge(
                      data: IconThemeData(
                        size: AppIconSizes.list,
                        color: c.textTertiary,
                      ),
                      child: trailing!,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _texts(AppTokens t) {
    final titleText = Text(
      title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: t.text.body.copyWith(
        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
        color: selected ? t.colors.accentInk : t.colors.textPrimary,
      ),
    );
    if (subtitle == null) return titleText;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        titleText,
        Text(
          subtitle!,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: t.text.caption.copyWith(
            fontWeight: FontWeight.w400,
            color: t.colors.textSecondary,
          ),
        ),
      ],
    );
  }
}
