import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/shell/shell_destinations.dart';
import 'package:mosaic/app/shell/window_controls.dart';
import 'package:mosaic/core/module/nav_child.dart';
import 'package:mosaic/core/platform/window/desktop_window.dart';
import 'package:mosaic/core/services/settings/settings.dart';
import 'package:mosaic/design/components/pressable.dart';
import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/components/tooltip.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/controls.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';

/// 完整侧栏的宽度（用户可以拖动右边缘调整，200–280，保存在 `shell.sidebarWidth`）。
final sidebarWidthProvider = NotifierProvider<SidebarWidthController, double>(
  SidebarWidthController.new,
);

class SidebarWidthController extends Notifier<double> {
  static const String key = 'sidebarWidth';

  @override
  double build() {
    final saved = ref
        .watch(settingsServiceProvider)
        .scope('shell')
        .getDouble(key);
    return _clamp(saved ?? AppLayout.sidebarWidth);
  }

  /// 拖动中：只改显示，不保存
  void drag(double delta) => state = _clamp(state + delta);

  /// 松手：保存
  Future<void> save() =>
      ref.read(settingsServiceProvider).scope('shell').setDouble(key, state);

  static double _clamp(double w) =>
      w.clamp(AppLayout.sidebarMinDragWidth, AppLayout.sidebarMaxDragWidth);
}

/// 完整侧栏（窗口宽度 ≥ 1000）：标题区 + 「模块」+ 入口列表；右边缘可以拖动改宽度。
class Sidebar extends ConsumerWidget {
  const Sidebar({
    super.key,
    required this.destinations,
    required this.current,
    required this.onSelect,
    this.location = '',
    this.onSelectChild,
  });

  final List<ShellDestination> destinations;
  final ShellDestination? current;
  final ValueChanged<ShellDestination> onSelect;

  /// 当前地址：当前模块有子入口时，用它判断哪一项选中
  final String location;
  final ValueChanged<NavChild>? onSelectChild;

  List<Widget> _items(ShellDestination d) {
    final isCurrent = d.id == current?.id;
    final kids = isCurrent ? d.children : const <NavChild>[];
    final activeKid = kids.where((k) => k.matches(location)).firstOrNull;
    return [
      _SidebarItem(
        destination: d,
        selected: isCurrent,
        // 子入口选中时，模块这一行只把图标和文字变强调色，不画选中底色
        highlight: isCurrent && activeKid == null,
        onTap: () => onSelect(d),
      ),
      for (final k in kids)
        _SidebarChildItem(
          child: k,
          selected: k == activeKid,
          onTap: () => onSelectChild?.call(k),
        ),
    ];
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final width = ref.watch(sidebarWidthProvider);
    return Stack(
      children: [
        GlassPanel(
          kind: GlassKind.sidebar,
          child: SizedBox(
            width: width,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(
                    height: AppLayout.titleBarHeight,
                    child: _SidebarTitleArea(),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.sm,
                      AppSpacing.xs,
                      AppSpacing.sm,
                      AppSpacing.xs,
                    ),
                    child: Text(
                      context.l10n.shell_modulesHeader,
                      style: t.text.caption.copyWith(
                        fontWeight: FontWeight.w600,
                        color: t.colors.textSecondary,
                      ),
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.only(bottom: AppSpacing.md),
                      children: [
                        for (final d in destinations)
                          if (!d.pinned) ..._items(d),
                      ],
                    ),
                  ),
                  // 固定在最下面的入口（设置）
                  for (final d in destinations)
                    if (d.pinned) ..._items(d),
                  if (destinations.any((d) => d.pinned))
                    const SizedBox(height: AppSpacing.sm),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          top: 0,
          bottom: 0,
          right: 0,
          width: ControlSizes.resizeHandleWidth,
          child: MouseRegion(
            cursor: SystemMouseCursors.resizeColumn,
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onHorizontalDragUpdate: (d) =>
                  ref.read(sidebarWidthProvider.notifier).drag(d.delta.dx),
              onHorizontalDragEnd: (_) =>
                  ref.read(sidebarWidthProvider.notifier).save(),
            ),
          ),
        ),
      ],
    );
  }
}

/// 侧栏顶部的标题区：可以拖动窗口；左上角放「mac 圆点」窗口按钮，或者显示 App 名字。
class _SidebarTitleArea extends ConsumerWidget {
  const _SidebarTitleArea();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final placement = windowButtonsPlacement(ref);
    final window = ref.watch(desktopWindowProvider);
    final Widget leading = switch (placement) {
      WindowButtonsPlacement.leftDots => const MacWindowDots(),
      // macOS 的红绿灯由系统画在这个位置，留出空白
      _ when window?.usesNativeButtons ?? false => const SizedBox(
        width: AppLayout.nativeButtonsWidth,
      ),
      _ => Text(
        'Mosaic',
        style: t.text.callout.copyWith(fontWeight: FontWeight.w600),
      ),
    };
    return Row(
      children: [
        Padding(
          padding: const EdgeInsets.only(left: AppSpacing.sm),
          child: leading,
        ),
        const Expanded(child: WindowDragArea()),
      ],
    );
  }
}

class _SidebarItem extends StatelessWidget {
  const _SidebarItem({
    required this.destination,
    required this.selected,
    required this.highlight,
    required this.onTap,
  });

  final ShellDestination destination;

  /// 当前模块：图标变强调色、文字加粗
  final bool selected;

  /// 画选中底色（当前模块、并且没有选中的子入口）
  final bool highlight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = t.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
      child: Pressable(
        onPressed: onTap,
        selected: selected,
        semanticLabel: destination.label,
        builder: (context, states) => FocusRing(
          visible: states.contains(WidgetState.focused),
          radius: t.radii.md,
          child: AnimatedSurface(
            stateKey: (states.key, highlight),
            radius: t.radii.md,
            color: highlight
                ? c.fillStrong
                : states.contains(WidgetState.hovered)
                ? c.fill
                : const Color(0x00000000),
            child: SizedBox(
              height: t.density.sidebarRow,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                child: Row(
                  children: [
                    Icon(
                      selected ? destination.selectedIcon : destination.icon,
                      size: AppIconSizes.list,
                      color: selected ? c.accentInk : c.textSecondary,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        destination.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.text.callout.copyWith(
                          fontWeight: selected
                              ? FontWeight.w600
                              : FontWeight.w500,
                        ),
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

/// 当前模块下面的子入口（比如音乐的「专辑」）：缩进一级，图标小一号。
class _SidebarChildItem extends StatelessWidget {
  const _SidebarChildItem({
    required this.child,
    required this.selected,
    required this.onTap,
  });

  final NavChild child;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = t.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
      child: Pressable(
        onPressed: onTap,
        selected: selected,
        semanticLabel: child.label,
        builder: (context, states) => FocusRing(
          visible: states.contains(WidgetState.focused),
          radius: t.radii.md,
          child: AnimatedSurface(
            stateKey: (states.key, selected),
            radius: t.radii.md,
            color: selected
                ? c.fillStrong
                : states.contains(WidgetState.hovered)
                ? c.fill
                : const Color(0x00000000),
            child: SizedBox(
              height: t.density.sidebarRow,
              child: Padding(
                // 缩进到父级文字的位置：父级的内边距 + 图标 + 间距
                padding: const EdgeInsets.only(
                  left: AppSpacing.sm + AppIconSizes.list + AppSpacing.sm,
                  right: AppSpacing.sm,
                ),
                child: Row(
                  children: [
                    Icon(
                      child.icon,
                      size: AppIconSizes.list,
                      color: selected ? c.accentInk : c.textSecondary,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        child.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.text.callout.copyWith(
                          fontWeight: selected
                              ? FontWeight.w600
                              : FontWeight.w500,
                        ),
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

/// 图标侧栏（窗口宽度 600–1000）：只有图标，鼠标停留时显示名字。
class NavRail extends ConsumerWidget {
  const NavRail({
    super.key,
    required this.destinations,
    required this.current,
    required this.onSelect,
  });

  final List<ShellDestination> destinations;
  final ShellDestination? current;
  final ValueChanged<ShellDestination> onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dots = windowButtonsPlacement(ref) == WindowButtonsPlacement.leftDots;
    return GlassPanel(
      kind: GlassKind.sidebar,
      child: SizedBox(
        width: AppLayout.railWidth,
        child: Column(
          children: [
            SizedBox(
              height: AppLayout.titleBarHeight,
              child: Stack(
                children: [
                  const Positioned.fill(child: WindowDragArea()),
                  if (dots) const Center(child: MacWindowDots()),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                children: [
                  for (final d in destinations)
                    if (!d.pinned)
                      _RailItem(
                        destination: d,
                        selected: d.id == current?.id,
                        onTap: () => onSelect(d),
                      ),
                ],
              ),
            ),
            for (final d in destinations)
              if (d.pinned)
                _RailItem(
                  destination: d,
                  selected: d.id == current?.id,
                  onTap: () => onSelect(d),
                ),
            if (destinations.any((d) => d.pinned))
              const SizedBox(height: AppSpacing.xs),
          ],
        ),
      ),
    );
  }
}

class _RailItem extends StatelessWidget {
  const _RailItem({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final ShellDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = t.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Center(
        child: AppTooltip(
          message: destination.label,
          child: Pressable(
            onPressed: onTap,
            selected: selected,
            semanticLabel: destination.label,
            builder: (context, states) => FocusRing(
              visible: states.contains(WidgetState.focused),
              radius: t.radii.md,
              child: AnimatedSurface(
                stateKey: (states.key, selected),
                radius: t.radii.md,
                color: selected
                    ? c.fillStrong
                    : states.contains(WidgetState.hovered)
                    ? c.fill
                    : const Color(0x00000000),
                child: SizedBox.square(
                  dimension: ControlSizes.railItem,
                  child: Icon(
                    selected ? destination.selectedIcon : destination.icon,
                    size: AppIconSizes.toolbar,
                    color: selected ? c.accentInk : c.textSecondary,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
