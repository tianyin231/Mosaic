import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/pressable.dart';
import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/controls.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/motion.dart';
import 'package:mosaic/design/tokens/radii.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';

/// 菜单里的一项：菜单项或者分隔线。
sealed class AppMenuEntry {
  const AppMenuEntry();
}

/// 菜单项。
class AppMenuItem extends AppMenuEntry {
  const AppMenuItem({
    required this.label,
    required this.onSelected,
    this.icon,
    this.shortcut,
    this.destructive = false,
    this.enabled = true,
  });

  final String label;
  final VoidCallback onSelected;
  final IconData? icon;

  /// 右边显示的快捷键提示，比如「Ctrl C」（只是显示，快捷键本身要另外注册）
  final String? shortcut;

  /// 删除这类危险操作，文字用红色
  final bool destructive;

  final bool enabled;
}

/// 分隔线。
class AppMenuDivider extends AppMenuEntry {
  const AppMenuDivider();
}

/// 给子组件加上右键菜单：电脑上点鼠标右键，手机上长按（带中等触感）。
class AppContextMenu extends StatelessWidget {
  const AppContextMenu({super.key, required this.entries, required this.child});

  final List<AppMenuEntry> entries;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mobile = context.tokens.formFactor == FormFactor.mobile;
    return GestureDetector(
      onSecondaryTapUp: (d) =>
          showAppMenu(context, position: d.globalPosition, entries: entries),
      onLongPressStart: mobile
          ? (d) => showAppMenu(
              context,
              position: d.globalPosition,
              entries: entries,
            )
          : null,
      child: child,
    );
  }
}

/// 在 [position]（全局坐标）弹出菜单。菜单会自动避开屏幕边缘：右边放不下就往左弹，下面放不下就往上弹。
///
/// 选中某一项时先关闭菜单，再执行它的 onSelected。点菜单外面或按 Esc 关闭。
/// 键盘：上下方向键在菜单项之间移动，回车选中。
Future<void> showAppMenu(
  BuildContext context, {
  required Offset position,
  required List<AppMenuEntry> entries,
}) {
  // 推到最外层的导航栈上，菜单才能盖在 Dock、侧栏上面，避开的是整个窗口的边缘
  final navigator = Navigator.of(context, rootNavigator: true);
  final local = (navigator.context.findRenderObject()! as RenderBox)
      .globalToLocal(position);
  return navigator.push(
    _MenuRoute(
      position: local,
      entries: entries,
      label: context.l10n.design_closeMenu,
      themes: InheritedTheme.capture(from: context, to: navigator.context),
    ),
  );
}

class _MenuRoute extends PopupRoute<void> {
  _MenuRoute({
    required this.position,
    required this.entries,
    required this.label,
    required this.themes,
  });

  final Offset position;
  final List<AppMenuEntry> entries;

  /// 遮罩的读屏文字「关闭菜单」
  final String label;
  final CapturedThemes themes;

  @override
  Color? get barrierColor => null;

  @override
  bool get barrierDismissible => true;

  @override
  String? get barrierLabel => label;

  @override
  Duration get transitionDuration => AppMotion.micro;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final padding = MediaQuery.paddingOf(context);
    return themes.wrap(
      CustomSingleChildLayout(
        delegate: _MenuLayout(position: position, safeArea: padding),
        child: _MenuPanel(entries: entries),
      ),
    );
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: AppMotion.microCurve,
    );
    return FadeTransition(
      opacity: curved,
      child: ScaleTransition(
        scale: Tween(
          begin: AppMotion.popoverEnterScale,
          end: 1.0,
        ).animate(curved),
        alignment: Alignment.topLeft,
        child: child,
      ),
    );
  }
}

/// 把菜单放在点击位置，并保证不超出屏幕。
class _MenuLayout extends SingleChildLayoutDelegate {
  const _MenuLayout({required this.position, required this.safeArea});

  final Offset position;
  final EdgeInsets safeArea;

  static const double _margin = AppSpacing.sm;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints.loose(constraints.biggest)
          .deflate(safeArea + const EdgeInsets.all(_margin));

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    var x = position.dx;
    var y = position.dy;
    if (x + childSize.width > size.width - safeArea.right - _margin) {
      x = position.dx - childSize.width;
    }
    if (y + childSize.height > size.height - safeArea.bottom - _margin) {
      y = position.dy - childSize.height;
    }
    final minX = safeArea.left + _margin;
    final minY = safeArea.top + _margin;
    x = x.clamp(
      minX,
      math.max(minX, size.width - safeArea.right - _margin - childSize.width),
    );
    y = y.clamp(
      minY,
      math.max(
        minY,
        size.height - safeArea.bottom - _margin - childSize.height,
      ),
    );
    return Offset(x, y);
  }

  @override
  bool shouldRelayout(_MenuLayout old) =>
      old.position != position || old.safeArea != safeArea;
}

class _MenuPanel extends StatelessWidget {
  const _MenuPanel({required this.entries});

  final List<AppMenuEntry> entries;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minWidth: ControlSizes.menuMinWidth,
        maxWidth: ControlSizes.menuMaxWidth,
      ),
      child: IntrinsicWidth(
        child: GlassPanel(
          kind: GlassKind.popover,
          radius: t.radii.md,
          shadows: t.shadows.floating,
          padding: const EdgeInsets.all(AppSpacing.xs),
          child: FocusTraversalGroup(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final entry in entries)
                    switch (entry) {
                      AppMenuItem() => _MenuItemView(item: entry),
                      AppMenuDivider() => Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.xs,
                          horizontal: AppSpacing.sm,
                        ),
                        child: SizedBox(
                          height: 1,
                          child: ColoredBox(color: t.colors.separator),
                        ),
                      ),
                    },
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MenuItemView extends StatelessWidget {
  const _MenuItemView({required this.item});

  final AppMenuItem item;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = t.colors;
    final sizes = ControlSizes.of(t.formFactor);
    final radius = AppRadii.nested(t.radii.md, AppSpacing.xs);
    return Pressable(
      pressScale: null,
      onPressed: item.enabled
          ? () {
              Navigator.of(context).pop();
              item.onSelected();
            }
          : null,
      builder: (context, states) {
        final active =
            states.contains(WidgetState.hovered) ||
            states.contains(WidgetState.focused) ||
            states.contains(WidgetState.pressed);
        final fg = item.destructive ? c.dangerInk : c.textPrimary;
        return DisabledFade(
          disabled: !item.enabled,
          child: AnimatedSurface(
            stateKey: states.key,
            radius: radius,
            color: active ? c.fillStrong : const Color(0x00000000),
            child: SizedBox(
              height: sizes.menuItemHeight,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                child: Row(
                  children: [
                    if (item.icon != null) ...[
                      Icon(
                        item.icon,
                        size: AppIconSizes.list,
                        color: item.destructive ? c.dangerInk : c.textSecondary,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                    ],
                    Expanded(
                      child: Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.text.callout.copyWith(color: fg),
                      ),
                    ),
                    if (item.shortcut != null) ...[
                      const SizedBox(width: AppSpacing.lg),
                      Text(
                        item.shortcut!,
                        style: t.text.caption.copyWith(color: c.textTertiary),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
