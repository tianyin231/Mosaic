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
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';

/// 底部悬浮的玻璃 Dock（窗口宽度 < 600）：最多 5 个入口，再多就把后面的收进「更多」。
class Dock extends StatelessWidget {
  const Dock({
    super.key,
    required this.destinations,
    required this.current,
    required this.onSelect,
  });

  final List<ShellDestination> destinations;
  final ShellDestination? current;
  final ValueChanged<ShellDestination> onSelect;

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
    const height = ControlSizes.dockItemHeight + ControlSizes.dockPadding * 2;

    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: context.l10n.shell_moduleNav,
      child: GlassPanel(
        kind: GlassKind.bar,
        radius: height / 2,
        padding: const EdgeInsets.all(ControlSizes.dockPadding),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final d in visible)
              _DockItem(
                label: d.label,
                icon: d.id == current?.id ? d.selectedIcon : d.icon,
                selected: d.id == current?.id,
                onTap: () => onSelect(d),
              ),
            if (overflow)
              _DockItem(
                label: context.l10n.shell_more,
                icon: AppIcons.dotsThree,
                selected: hidden.any((d) => d.id == current?.id),
                onTap: () => _showMore(context, hidden),
              ),
          ],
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
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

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
              width: ControlSizes.dockItemWidth,
              height: ControlSizes.dockItemHeight,
              child: ExcludeSemantics(
                child: Column(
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
