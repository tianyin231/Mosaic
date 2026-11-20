import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/shell/dock.dart';
import 'package:mosaic/app/shell/shell_destinations.dart';
import 'package:mosaic/app/shell/side_nav.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';

/// 响应式外壳（DESIGN.md 第 9 节），**按窗口宽度**选导航方式，不按平台：
///
/// - ≥ 1000：完整侧栏（可以拖动右边缘改宽度）+ 工具栏
/// - 600–1000：图标侧栏 + 工具栏
/// - < 600：底部悬浮 Dock，页面内容自动在底部留出 Dock 的位置
///
/// 窗口拖窄、拖宽时会自动切换，切换时各模块的页面状态不会丢。
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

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

    // 最底层是「窗口」：P1-6 / P1-7 换成窗口材质和背景图
    return ColoredBox(
      color: t.colors.bgBase,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final style = AppLayout.navStyleFor(constraints.maxWidth);
          if (style == NavStyle.dock) {
            return _DockLayout(
              dock: Dock(
                destinations: destinations,
                current: current,
                onSelect: _select,
              ),
              child: navigationShell,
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
                )
              else
                NavRail(
                  destinations: destinations,
                  current: current,
                  onSelect: _select,
                ),
              SizedBox(width: 1, child: ColoredBox(color: t.colors.separator)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Toolbar(title: current?.label ?? ''),
                    Expanded(child: navigationShell),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// 内容区顶部的工具栏：现在只有标题。P1-6 让它可以拖动窗口、放窗口按钮，P1-9 放搜索框。
class _Toolbar extends StatelessWidget {
  const _Toolbar({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: t.colors.content,
        border: Border(bottom: BorderSide(color: t.colors.separator)),
      ),
      child: SizedBox(
        height: AppLayout.titleBarHeight,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: AppLayout.pageInset(t.formFactor),
          ),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Semantics(
              header: true,
              child: Text(title, style: t.text.headline),
            ),
          ),
        ),
      ),
    );
  }
}

/// 手机布局：内容铺满，Dock 悬浮在底部。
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
