import 'package:material_ui/material_ui.dart' show Tooltip;
import 'package:flutter/widgets.dart';

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/app_shape.dart';
import 'package:mosaic/design/components/pressable.dart';
import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/colors.dart';
import 'package:mosaic/design/tokens/controls.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/motion.dart';
import 'package:mosaic/design/tokens/spacing.dart';

/// 按钮的样式。一个界面里最多只有一个 [primary]（DESIGN.md 第 12 节）。
enum AppButtonVariant {
  /// 强调色底：最重要的操作
  primary,

  /// 浅灰底：普通操作（默认）
  secondary,

  /// 没有底色、强调色文字：次要操作，比如「取消」旁边的链接式按钮
  plain,

  /// 浅灰底、红色文字：删除这类危险操作
  destructive,
}

/// 文字按钮，可以带一个图标。
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.variant = AppButtonVariant.secondary,
    this.expand = false,
    this.focusNode,
    this.autofocus = false,
  });

  final String label;

  /// 为 null 时按钮是禁用状态
  final VoidCallback? onPressed;

  final IconData? icon;
  final AppButtonVariant variant;

  /// 撑满父组件的宽度（比如手机上 Sheet 底部的按钮）
  final bool expand;

  final FocusNode? focusNode;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final sizes = ControlSizes.of(t.formFactor);
    return Pressable(
      onPressed: onPressed,
      focusNode: focusNode,
      autofocus: autofocus,
      builder: (context, states) {
        final (bg, fg) = _colors(t.colors, states);
        final style = t.text.callout.copyWith(
          fontWeight: FontWeight.w600,
          color: fg,
        );
        return DisabledFade(
          disabled: states.contains(WidgetState.disabled),
          child: FocusRing(
            visible: states.contains(WidgetState.focused),
            radius: t.radii.sm,
            child: AnimatedSurface(
              radius: t.radii.sm,
              color: bg,
              child: SizedBox(
                height: sizes.buttonHeight,
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: sizes.buttonPadding,
                  ),
                  child: Row(
                    mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (icon != null) ...[
                        Icon(icon, size: AppIconSizes.list, color: fg),
                        const SizedBox(width: AppSpacing.xs + AppSpacing.xxs),
                      ],
                      Flexible(
                        child: Text(
                          label,
                          style: style,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// 各种样式在各种状态下的（底色, 文字色）。
  (Color, Color) _colors(AppColors c, Set<WidgetState> states) {
    final hovered = states.contains(WidgetState.hovered);
    final pressed = states.contains(WidgetState.pressed);
    switch (variant) {
      case AppButtonVariant.primary:
        final bg = pressed
            ? c.accentFillPressed
            : (hovered ? c.accentFillHover : c.accentFill);
        return (bg, c.onAccent);
      case AppButtonVariant.secondary:
      case AppButtonVariant.destructive:
        final fg = variant == AppButtonVariant.destructive
            ? c.dangerInk
            : c.textPrimary;
        if (pressed) return (Color.alphaBlend(c.fill, c.fillStrong), fg);
        return (hovered ? c.fillStrong : c.fill, fg);
      case AppButtonVariant.plain:
        if (pressed) return (c.fillStrong, c.accentInk);
        return (hovered ? c.fill : _transparent, c.accentInk);
    }
  }
}

/// 只有图标的按钮：工具栏、播放控制这类地方用。
///
/// [tooltip] 必填：鼠标停留时显示，读屏软件也会读出来。
class AppIconButton extends StatelessWidget {
  const AppIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.selected = false,
    this.selectedIcon,
    this.size,
    this.iconSize,
    this.focusNode,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  /// 选中状态（比如「随机播放」打开了）：图标变成强调色
  final bool selected;

  /// 选中时换用的图标，一般是实心版（AppIcons.xxxFill）
  final IconData? selectedIcon;

  /// 按钮边长，默认：电脑 28，手机 44
  final double? size;

  /// 图标大小，默认：电脑 16，手机 24
  final double? iconSize;

  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = t.colors;
    final mobile = t.formFactor == FormFactor.mobile;
    final box = size ?? ControlSizes.of(t.formFactor).iconButton;
    return Tooltip(
      message: tooltip,
      waitDuration: AppMotion.tooltipDelay,
      excludeFromSemantics: true,
      decoration: ShapeDecoration(
        color: c.bgElevated,
        shape: _tooltipShape(t),
        shadows: t.shadows.floating,
      ),
      textStyle: t.text.caption.copyWith(color: c.textPrimary),
      child: Pressable(
        onPressed: onPressed,
        focusNode: focusNode,
        semanticLabel: tooltip,
        selected: selected,
        builder: (context, states) {
          final hovered = states.contains(WidgetState.hovered);
          final pressed = states.contains(WidgetState.pressed);
          final fg = selected
              ? c.accentInk
              : (hovered || pressed ? c.textPrimary : c.textSecondary);
          final bg = pressed ? c.fillStrong : (hovered ? c.fill : _transparent);
          return DisabledFade(
            disabled: states.contains(WidgetState.disabled),
            child: FocusRing(
              visible: states.contains(WidgetState.focused),
              radius: t.radii.sm,
              child: AnimatedSurface(
                radius: t.radii.sm,
                color: bg,
                child: SizedBox.square(
                  dimension: box,
                  child: Center(
                    child: Icon(
                      selected ? (selectedIcon ?? icon) : icon,
                      size:
                          iconSize ??
                          (mobile ? AppIconSizes.mobileNav : AppIconSizes.list),
                      color: fg,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  static ShapeBorder _tooltipShape(AppTokens t) =>
      AppShape.border(t.radii.sm, side: BorderSide(color: t.colors.separator));
}

const Color _transparent = Color(0x00000000);
