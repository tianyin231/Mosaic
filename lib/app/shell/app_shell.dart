import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/shell/background_layer.dart';
import 'package:mosaic/app/shell/dock.dart';
import 'package:mosaic/app/shell/shell_accessory_host.dart';
import 'package:mosaic/app/shell/shell_destinations.dart';
import 'package:mosaic/app/shell/side_nav.dart';
import 'package:mosaic/app/shell/toolbar_search.dart';
import 'package:mosaic/app/shell/window_controls.dart';
import 'package:mosaic/core/platform/window/desktop_window.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/core/platform/shortcuts.dart';
import 'package:mosaic/core/module/command_palette_intent.dart';
import 'package:mosaic/core/module/shell_accessory.dart';
import 'package:mosaic/design/components/toast.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/motion.dart';
import 'package:mosaic/l10n/l10n.dart';

/// 响应式外壳（DESIGN.md 第 9 节），**按窗口宽度**选导航方式，不按平台：
///
/// - ≥ 1000：完整侧栏（可以拖动右边缘改宽度）+ 工具栏
/// - 600–1000：图标侧栏 + 工具栏
/// - < 600：底部悬浮 Dock，页面内容自动在底部留出 Dock 的位置
///
/// 窗口拖窄、拖宽时会自动切换，切换时各模块的页面状态不会丢。
///
/// 模块的外壳挂件（迷你播放条，P2-9）：电脑上浮在内容区底部，手机上和 Dock 合成一块。
class AppShell extends ConsumerWidget {
  const AppShell({
    super.key,
    required this.navigationShell,
    this.location = '',
  });

  final StatefulNavigationShell navigationShell;

  /// 当前地址（侧栏的子入口靠它判断哪一项选中）
  final String location;

  void _select(BuildContext context, ShellDestination d) {
    final path = d.scriptPath;
    if (path != null) {
      context.go(path);
      return;
    }
    navigationShell.goBranch(
      d.branchIndex,
      // 再点一次当前模块：回到这个模块的第一页
      initialLocation: d.branchIndex == navigationShell.currentIndex,
    );
  }

  bool _isCurrent(ShellDestination d) =>
      d.branchIndex == navigationShell.currentIndex &&
      (d.scriptPath == null || d.scriptPath == location);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final destinations = shellDestinations(context, ref);
    final current = destinations.where(_isCurrent).firstOrNull;
    void select(ShellDestination d) => _select(context, d);
    final accessory = ref.watch(activeShellAccessoryProvider);

    // 最底层是「窗口」（DESIGN.md 7.1）：有背景图就画背景图；窗口能透出桌面（云母、亚克力、透明）时
    // 不画底色，让系统材质露出来；否则是实色
    final shell = ColoredBox(
      color: t.seeThrough ? const Color(0x00000000) : t.colors.bgBase,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final style = AppLayout.navStyleFor(constraints.maxWidth);
          if (style == NavStyle.dock) {
            final dock = _DockLayout(
              destinations: destinations,
              current: current,
              onSelect: select,
              accessory: accessory,
              child: navigationShell,
            );
            // 电脑窗口拖窄成手机布局时，顶部还要留一条标题栏：拖动窗口、放窗口按钮
            if (ref.watch(desktopWindowProvider) == null) {
              return _ContentSurface(child: dock);
            }
            return _ContentSurface(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _NarrowTitleBar(),
                  Expanded(child: dock),
                ],
              ),
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (style == NavStyle.sidebar)
                Sidebar(
                  destinations: destinations,
                  current: current,
                  onSelect: select,
                  location: location,
                  onSelectChild: (child) => context.go(child.location),
                )
              else
                NavRail(
                  destinations: destinations,
                  current: current,
                  onSelect: select,
                ),
              SizedBox(width: 1, child: ColoredBox(color: t.colors.separator)),
              Expanded(
                child: _ContentSurface(
                  child: ContentNavigator(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _Toolbar(title: current?.label ?? ''),
                        Expanded(
                          child: _BarLayout(
                            accessory: accessory,
                            child: ClipRect(child: navigationShell),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
    final warm = ShellAccessoryWarmup(child: shell);
    if (t.backdrop != WindowBackdrop.image) return warm;
    return Stack(
      fit: StackFit.expand,
      children: [const BackgroundLayer(), warm],
    );
  }
}

/// 内容区顶部的工具栏：标题 + 可以拖动窗口的空白；「Windows 原生」样式的窗口按钮放在最右边。
/// 中间是搜索框（点了打开命令面板）。
class _Toolbar extends ConsumerWidget {
  const _Toolbar({required this.title});

  final String title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final caption =
        windowButtonsPlacement(ref) == WindowButtonsPlacement.rightCaption;
    return DecoratedBox(
      // 不画底色：底色由内容区统一画，工具栏和页面是一整块
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: t.colors.separator)),
      ),
      child: SizedBox(
        height: AppLayout.titleBarHeight,
        // 搜索框固定宽度（最多 340，最多占工具栏一半），左右两边平分剩下的：
        // 搜索框正好在中间，窗口按钮贴着最右边。
        // （不能用 Flexible 按比例分：搜索框用不完的空间会被甩到最右边，把窗口按钮挤到中间）
        child: LayoutBuilder(
          builder: (context, constraints) => Row(
            children: [
              // 标题和右边的空白一样宽，搜索框正好在中间
              Expanded(
                child: WindowDragArea(
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: AppLayout.pageInset(t.formFactor),
                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Semantics(
                        header: true,
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.text.headline,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: math.min(
                  AppLayout.toolbarSearchWidth,
                  constraints.maxWidth / 2,
                ),
                child: const ToolbarSearch(),
              ),
              Expanded(
                child: Row(
                  children: [
                    const Expanded(child: WindowDragArea()),
                    if (caption) const WindowsCaptionButtons(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 电脑窗口很窄（Dock 布局）时顶部的标题栏：只有窗口按钮和拖动区域。
class _NarrowTitleBar extends ConsumerWidget {
  const _NarrowTitleBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final placement = windowButtonsPlacement(ref);
    final native = ref.watch(desktopWindowProvider)?.usesNativeButtons ?? false;
    return SizedBox(
      height: AppLayout.titleBarHeight,
      child: Row(
        children: [
          if (placement == WindowButtonsPlacement.leftDots)
            Padding(
              padding: EdgeInsets.only(
                left: AppLayout.pageInset(context.tokens.formFactor),
              ),
              child: const MacWindowDots(),
            ),
          if (native) const SizedBox(width: AppLayout.nativeButtonsWidth),
          const Expanded(child: WindowDragArea()),
          AppIconButton(
            icon: AppIcons.magnifyingGlass,
            tooltip: context.l10n.shell_searchWithShortcut(
              AppShortcuts.label(AppShortcuts.commandPalette),
            ),
            onPressed: () =>
                Actions.invoke(context, const OpenCommandPaletteIntent()),
          ),
          if (placement == WindowButtonsPlacement.rightCaption)
            const WindowsCaptionButtons()
          else
            const SizedBox(width: AppSpacing.sm),
        ],
      ),
    );
  }
}

/// 内容区的底色（DESIGN.md 7.1 第 3 层：bg × (1 − 透明度)）。
///
/// 整个内容区画一整块，**固定不动**：切换模块、推入新页面的动画只作用在页面内容上，
/// 不会露出缝，工具栏和页面也连成一片。页面自己不画底色。
class _ContentSurface extends StatelessWidget {
  const _ContentSurface({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      ColoredBox(color: context.tokens.colors.content, child: child);
}

/// 电脑布局：页面铺满内容区，外壳挂件浮在底部（左右和页面内容对齐）。
/// 有挂件时，告诉页面底部被挡住了多少（页面里的 SafeArea 自动避开）。
class _BarLayout extends StatelessWidget {
  const _BarLayout({required this.accessory, required this.child});

  final ShellAccessory? accessory;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final inset = AppLayout.pageInset(context.tokens.formFactor);
    final a = accessory;
    AppToast.shellBottomInset.value = a == null
        ? 0
        : AppLayout.shellBarClearance;
    return Stack(
      children: [
        Positioned.fill(
          child: MediaQuery(
            data: media.copyWith(
              padding: media.padding.copyWith(
                bottom:
                    media.padding.bottom +
                    (a == null ? 0 : AppLayout.shellBarClearance),
              ),
            ),
            child: child,
          ),
        ),
        Positioned(
          left: inset,
          right: inset,
          bottom: media.padding.bottom + AppLayout.shellBarBottomGap,
          height: AppLayout.shellBarHeight,
          child: AnimatedSwitcher(
            duration: AppMotion.standard,
            child: a == null
                ? const SizedBox.shrink()
                : KeyedSubtree(
                    key: ObjectKey(a),
                    child: a.build(context, ShellAccessorySlot.desktopBar),
                  ),
          ),
        ),
      ],
    );
  }
}

/// 手机布局：内容铺满，Dock 悬浮在底部；有外壳挂件时和 Dock 合成一块玻璃。
/// 往下滚动页面时（有挂件才会）收成一行：左边一个圆按钮代表导航，右边是挂件；往上滚或者点圆按钮恢复。
class _DockLayout extends StatefulWidget {
  const _DockLayout({
    required this.destinations,
    required this.current,
    required this.onSelect,
    required this.accessory,
    required this.child,
  });

  final List<ShellDestination> destinations;
  final ShellDestination? current;
  final ValueChanged<ShellDestination> onSelect;
  final ShellAccessory? accessory;
  final Widget child;

  @override
  State<_DockLayout> createState() => _DockLayoutState();
}

class _DockLayoutState extends State<_DockLayout> {
  bool _collapsed = false;

  bool _onScroll(UserScrollNotification n) {
    if (widget.accessory == null || n.metrics.axis != Axis.vertical) {
      return false;
    }
    final collapse = switch (n.direction) {
      ScrollDirection.reverse => true,
      ScrollDirection.forward => false,
      ScrollDirection.idle => _collapsed,
    };
    if (collapse != _collapsed) setState(() => _collapsed = collapse);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final a = widget.accessory;
    // 留白按展开时的高度算：收起时不改，免得滚动时页面跳
    final clearance =
        AppLayout.dockClearance +
        (a == null ? 0 : AppLayout.dockAccessoryHeight);
    AppToast.shellBottomInset.value = clearance;
    final collapsed = _collapsed && a != null;
    return Stack(
      children: [
        // 告诉页面底部被 Dock 挡住了多少：页面里的 SafeArea、列表的底部留白会自动避开
        Positioned.fill(
          child: NotificationListener<UserScrollNotification>(
            onNotification: _onScroll,
            child: MediaQuery(
              data: media.copyWith(
                padding: media.padding.copyWith(
                  bottom: media.padding.bottom + clearance,
                ),
              ),
              child: widget.child,
            ),
          ),
        ),
        Positioned(
          left: AppSpacing.sm,
          right: AppSpacing.sm,
          bottom: media.viewPadding.bottom + AppLayout.dockBottomGap,
          child: Center(
            child: Dock(
              destinations: widget.destinations,
              current: widget.current,
              onSelect: widget.onSelect,
              accessory: a == null
                  ? null
                  : a.build(context, ShellAccessorySlot.dockRow),
              collapsed: collapsed,
              onExpand: () => setState(() => _collapsed = false),
            ),
          ),
        ),
      ],
    );
  }
}
