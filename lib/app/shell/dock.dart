import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/shell/shell_destinations.dart';
import 'package:mosaic/design/components/list_tile.dart';
import 'package:mosaic/design/components/pressable.dart';
import 'package:mosaic/design/components/sheet.dart';
import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/controls.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/motion.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';

/// 底部悬浮的玻璃 Dock（窗口宽度 < 600）：最多 5 个入口，再多就把后面的收进「更多」。
///
/// 有外壳挂件（[accessory]，比如迷你播放条）时和它合成一块玻璃：上面一行是挂件，下面是导航。
/// [collapsed] 时整块收成一行：左边一个圆按钮（当前模块的图标，点了展开），右边是挂件。
class Dock extends StatefulWidget {
  const Dock({
    super.key,
    required this.destinations,
    required this.current,
    required this.onSelect,
    this.accessory,
    this.collapsed = false,
    this.onExpand,
  });

  final List<ShellDestination> destinations;
  final ShellDestination? current;
  final ValueChanged<ShellDestination> onSelect;
  final Widget? accessory;
  final bool collapsed;
  final VoidCallback? onExpand;

  @override
  State<Dock> createState() => _DockState();
}

class _DockState extends State<Dock> {
  // 挂件在「展开」「收起」两种排法之间搬家时保留状态
  final _accessoryKey = GlobalKey();

  List<ShellDestination> get destinations => widget.destinations;
  ShellDestination? get current => widget.current;
  ValueChanged<ShellDestination> get onSelect => widget.onSelect;

  @override
  Widget build(BuildContext context) {
    const max = ControlSizes.dockMaxItems;
    final overflow = destinations.length > max;
    final visible = overflow
        ? destinations.take(max - 1).toList()
        : destinations;
    final hidden = overflow
        ? destinations.skip(max - 1).toList()
        : const <ShellDestination>[];
    return LayoutBuilder(
      builder: (context, constraints) {
        // 地方不够时（电脑窗口拖到最窄、手机分屏）每个入口一起变窄，不超出屏幕。
        // 每个入口左右各有 xxs / 2 的空隙
        final count = visible.length + (overflow ? 1 : 0);
        final fit =
            (constraints.maxWidth - ControlSizes.dockPadding * 2) / count -
            AppSpacing.xxs;
        final itemWidth = fit.isFinite
            ? math.min(ControlSizes.dockItemWidth, math.max(0.0, fit))
            : ControlSizes.dockItemWidth;
        return _build(context, visible, hidden, overflow, itemWidth);
      },
    );
  }

  Widget _build(
    BuildContext context,
    List<ShellDestination> visible,
    List<ShellDestination> hidden,
    bool overflow,
    double itemWidth,
  ) {
    const height = ControlSizes.dockItemHeight + ControlSizes.dockPadding * 2;

    final items = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final d in visible)
          _DockItem(
            label: d.label,
            icon: d.id == current?.id ? d.selectedIcon : d.icon,
            selected: d.id == current?.id,
            width: itemWidth,
            onTap: () => onSelect(d),
          ),
        if (overflow)
          _DockItem(
            label: context.l10n.shell_more,
            icon: AppIcons.dotsThree,
            selected: hidden.any((d) => d.id == current?.id),
            width: itemWidth,
            onTap: () => _showMore(context, hidden),
          ),
      ],
    );
    final accessory = widget.accessory;
    if (accessory == null) {
      return Semantics(
        container: true,
        explicitChildNodes: true,
        label: context.l10n.shell_moduleNav,
        child: GlassPanel(
          kind: GlassKind.bar,
          radius: height / 2,
          padding: const EdgeInsets.all(ControlSizes.dockPadding),
          child: items,
        ),
      );
    }

    final t = context.tokens;
    final row = KeyedSubtree(
      key: _accessoryKey,
      child: SizedBox(height: AppLayout.dockAccessoryHeight, child: accessory),
    );
    final c = current;
    final content = widget.collapsed
        ? Row(
            children: [
              _DockItem(
                label: context.l10n.shell_moduleNav,
                icon: c?.selectedIcon ?? AppIcons.squaresFour,
                selected: false,
                compact: true,
                onTap: widget.onExpand ?? () {},
              ),
              Expanded(child: row),
            ],
          )
        : Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              row,
              Center(child: items),
            ],
          );
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: AppLayout.dockMaxWidth),
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        label: context.l10n.shell_moduleNav,
        child: GlassPanel(
          kind: GlassKind.bar,
          radius: t.radii.xl,
          padding: const EdgeInsets.all(ControlSizes.dockPadding),
          child: AnimatedSize(
            duration: AppMotion.standard,
            curve: AppMotion.standardCurve,
            alignment: Alignment.bottomCenter,
            child: content,
          ),
        ),
      ),
    );
  }

  void _showMore(BuildContext context, List<ShellDestination> hidden) {
    showAppSheet<void>(
      context,
      builder: (sheetContext) {
        final t = sheetContext.tokens;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Text(sheetContext.l10n.shell_more, style: t.text.title),
            ),
            for (final d in hidden)
              AppListTile(
                title: d.label,
                icon: d.id == current?.id ? d.selectedIcon : d.icon,
                selected: d.id == current?.id,
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  onSelect(d);
                },
              ),
          ],
        );
      },
    );
  }
}

class _DockItem extends StatelessWidget {
  const _DockItem({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
    this.compact = false,
    this.width = ControlSizes.dockItemWidth,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  /// 有文字的入口多宽：平时 [ControlSizes.dockItemWidth]，地方不够时 Dock 让它变窄
  final double width;

  /// 只有图标的圆按钮（Dock 收起时代表导航）
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = t.colors;
    final fg = selected ? c.accentInk : c.textSecondary;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs / 2),
      child: Pressable(
        onPressed: onTap,
        selected: selected,
        haptic: PressHaptic.selection,
        semanticLabel: label,
        builder: (context, states) => FocusRing(
          visible: states.contains(WidgetState.focused),
          radius: ControlSizes.dockItemHeight / 2,
          child: AnimatedSurface(
            stateKey: (states.key, selected),
            radius: ControlSizes.dockItemHeight / 2,
            color: selected
                ? c.fillStrong
                : states.contains(WidgetState.hovered)
                ? c.fill
                : const Color(0x00000000),
            child: SizedBox(
              width: compact ? ControlSizes.dockItemHeight : width,
              height: ControlSizes.dockItemHeight,
              child: ExcludeSemantics(
                child: compact
                    ? Icon(icon, size: AppIconSizes.mobileNav, color: fg)
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(icon, size: AppIconSizes.mobileNav, color: fg),
                          const SizedBox(height: AppSpacing.xxs),
                          Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.clip,
                            style: t.text.caption.copyWith(
                              fontWeight: FontWeight.w600,
                              color: fg,
                              height: 1,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
