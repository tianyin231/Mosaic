import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/shell/background_layer.dart';
import 'package:mosaic/app/shell/dock.dart';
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
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/l10n/l10n.dart';

/// 响应式外壳（DESIGN.md 第 9 节），**按窗口宽度**选导航方式，不按平台：
///
/// - ≥ 1000：完整侧栏（可以拖动右边缘改宽度）+ 工具栏
/// - 600–1000：图标侧栏 + 工具栏
/// - < 600：底部悬浮 Dock，页面内容自动在底部留出 Dock 的位置
///
/// 窗口拖窄、拖宽时会自动切换，切换时各模块的页面状态不会丢。
class AppShell extends ConsumerWidget {
  const AppShell({
    super.key,
    required this.navigationShell,
    this.location = '',
  });

  final StatefulNavigationShell navigationShell;

  /// 当前地址（侧栏的子入口靠它判断哪一项选中）
  final String location;

  void _select(ShellDestination d) => navigationShell.goBranch(
    d.branchIndex,
    // 再点一次当前模块：回到这个模块的第一页
    initialLocation: d.branchIndex == navigationShell.currentIndex,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final destinations = shellDestinations(context, ref);
    final current = destinations
        .where((d) => d.branchIndex == navigationShell.currentIndex)
        .firstOrNull;

    // 最底层是「窗口」（DESIGN.md 7.1）：有背景图就画背景图；窗口能透出桌面（云母、亚克力、透明）时
    // 不画底色，让系统材质露出来；否则是实色
    final shell = ColoredBox(
      color: t.seeThrough ? const Color(0x00000000) : t.colors.bgBase,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final style = AppLayout.navStyleFor(constraints.maxWidth);
          if (style == NavStyle.dock) {
            final dock = _DockLayout(
              dock: Dock(
                destinations: destinations,
                current: current,
                onSelect: _select,
              ),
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
                  onSelect: _select,
                  location: location,
                  onSelectChild: (child) => context.go(child.location),
                )
              else
                NavRail(
                  destinations: destinations,
                  current: current,
                  onSelect: _select,
                ),
              SizedBox(width: 1, child: ColoredBox(color: t.colors.separator)),
              Expanded(
                child: _ContentSurface(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Toolbar(title: current?.label ?? ''),
                      Expanded(child: ClipRect(child: navigationShell)),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
    if (t.backdrop != WindowBackdrop.image) return shell;
    return Stack(
      fit: StackFit.expand,
      children: [const BackgroundLayer(), shell],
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

/// 手机布局：内容铺满，Dock 悬浮在底部。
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

class _DockLayout extends StatelessWidget {
  const _DockLayout({required this.dock, required this.child});

  final Widget dock;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return Stack(
      children: [
        // 告诉页面底部被 Dock 挡住了多少：页面里的 SafeArea、列表的底部留白会自动避开
        Positioned.fill(
          child: MediaQuery(
            data: media.copyWith(
              padding: media.padding.copyWith(
                bottom: media.padding.bottom + AppLayout.dockClearance,
              ),
            ),
            child: child,
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: media.viewPadding.bottom + AppLayout.dockBottomGap,
          child: Center(child: dock),
        ),
      ],
    );
  }
}
