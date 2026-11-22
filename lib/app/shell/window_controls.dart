import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/core/platform/window/desktop_window.dart';
import 'package:mosaic/design/components/pressable.dart';
import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/theme/appearance.dart';
import 'package:mosaic/design/tokens/controls.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/window_colors.dart';
import 'package:mosaic/l10n/l10n.dart';

/// 现在应该在哪里、画哪种窗口按钮（DESIGN.md 第 11 节）。
enum WindowButtonsPlacement {
  /// 没有可以控制的窗口（手机），或者系统自己画按钮（macOS），什么都不画
  none,

  /// 左上角三个圆点
  leftDots,

  /// 右上角 Windows 风格的三个按钮
  rightCaption,
}

WindowButtonsPlacement windowButtonsPlacement(WidgetRef ref) {
  final window = ref.watch(desktopWindowProvider);
  if (window == null || window.usesNativeButtons) {
    return WindowButtonsPlacement.none;
  }
  final style = ref.watch(appearanceProvider.select((a) => a.windowControls));
  return style == WindowControlsStyle.macDots
      ? WindowButtonsPlacement.leftDots
      : WindowButtonsPlacement.rightCaption;
}

/// 标题栏里可以拖动窗口的空白区域：按住拖动窗口，双击最大化 / 还原。
///
/// 只包住空白的地方，**不要包住按钮**：双击识别会让里面按钮的单击慢半拍。
class WindowDragArea extends ConsumerWidget {
  const WindowDragArea({super.key, this.child});

  final Widget? child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final window = ref.watch(desktopWindowProvider);
    final content = child ?? const SizedBox.expand();
    if (window == null) return content;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onPanStart: (_) => window.startDragging(),
      onDoubleTap: window.toggleMaximize,
      child: content,
    );
  }
}

/// 「mac 圆点」窗口按钮：关闭、最小化、最大化。鼠标移上去时显示符号。
class MacWindowDots extends ConsumerStatefulWidget {
  const MacWindowDots({super.key});

  @override
  ConsumerState<MacWindowDots> createState() => _MacWindowDotsState();
}

class _MacWindowDotsState extends ConsumerState<MacWindowDots> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final window = ref.watch(desktopWindowProvider);
    if (window == null) return const SizedBox.shrink();
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Dot(
            color: WindowButtonColors.close,
            glyph: AppIcons.x,
            label: context.l10n.shell_windowClose,
            showGlyph: _hovered,
            onTap: window.close,
          ),
          const SizedBox(width: ControlSizes.windowDotGap),
          _Dot(
            color: WindowButtonColors.minimize,
            glyph: AppIcons.minus,
            label: context.l10n.shell_windowMinimize,
            showGlyph: _hovered,
            onTap: window.minimize,
          ),
          const SizedBox(width: ControlSizes.windowDotGap),
          ValueListenableBuilder<bool>(
            valueListenable: window.maximized,
            builder: (context, maximized, _) => _Dot(
              color: WindowButtonColors.zoom,
              glyph: AppIcons.plus,
              label: maximized
                  ? context.l10n.shell_windowRestore
                  : context.l10n.shell_windowMaximize,
              showGlyph: _hovered,
              onTap: window.toggleMaximize,
            ),
          ),
        ],
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({
    required this.color,
    required this.glyph,
    required this.label,
    required this.showGlyph,
    required this.onTap,
  });

  final Color color;
  final IconData glyph;
  final String label;
  final bool showGlyph;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const size = ControlSizes.windowDot;
    return Pressable(
      onPressed: onTap,
      pressScale: null,
      semanticLabel: label,
      builder: (context, states) => FocusRing(
        visible: states.contains(WidgetState.focused),
        radius: size / 2,
        child: AppSurface(
          radius: size / 2,
          color: states.contains(WidgetState.pressed)
              ? Color.alphaBlend(WindowButtonColors.dotStroke, color)
              : color,
          strokeColor: WindowButtonColors.dotStroke,
          child: SizedBox.square(
            dimension: size,
            child: showGlyph
                ? Icon(
                    glyph,
                    size: ControlSizes.windowDotGlyph,
                    color: WindowButtonColors.dotGlyph,
                  )
                : null,
          ),
        ),
      ),
    );
  }
}

/// 「Windows 原生」窗口按钮：最小化、最大化 / 还原、关闭。关闭按钮悬停时是红底白字。
class WindowsCaptionButtons extends ConsumerWidget {
  const WindowsCaptionButtons({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final window = ref.watch(desktopWindowProvider);
    if (window == null) return const SizedBox.shrink();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _CaptionButton(
          icon: AppIcons.minus,
          label: context.l10n.shell_windowMinimize,
          onTap: window.minimize,
        ),
        ValueListenableBuilder<bool>(
          valueListenable: window.maximized,
          builder: (context, maximized, _) => _CaptionButton(
            icon: maximized ? AppIcons.copy : AppIcons.square,
            label: maximized
                ? context.l10n.shell_windowRestore
                : context.l10n.shell_windowMaximize,
            onTap: window.toggleMaximize,
          ),
        ),
        _CaptionButton(
          icon: AppIcons.x,
          label: context.l10n.shell_windowClose,
          onTap: window.close,
          isClose: true,
        ),
      ],
    );
  }
}

class _CaptionButton extends StatelessWidget {
  const _CaptionButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isClose = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isClose;

  @override
  Widget build(BuildContext context) {
    final c = context.tokens.colors;
    return Pressable(
      onPressed: onTap,
      pressScale: null,
      semanticLabel: label,
      builder: (context, states) {
        final hovered = states.contains(WidgetState.hovered);
        final pressed = states.contains(WidgetState.pressed);
        final Color bg;
        if (isClose && (hovered || pressed)) {
          bg = pressed
              ? WindowButtonColors.closePressed
              : WindowButtonColors.closeHover;
        } else {
          bg = pressed
              ? c.fillStrong
              : (hovered ? c.fill : const Color(0x00000000));
        }
        final fg = isClose && (hovered || pressed)
            ? WindowButtonColors.closeGlyph
            : c.textPrimary;
        return AnimatedSurface(
          radius: 0,
          color: bg,
          stateKey: states.key,
          child: SizedBox(
            width: ControlSizes.captionButtonWidth,
            height: AppLayout.titleBarHeight,
            child: Icon(icon, size: ControlSizes.captionGlyph, color: fg),
          ),
        );
      },
    );
  }
}
