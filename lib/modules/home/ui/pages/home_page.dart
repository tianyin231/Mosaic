import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/core/module/module_providers.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/empty_state.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/home/domain/greeting.dart';
import 'package:mosaic/modules/home/ui/home_texts.dart';
import 'package:mosaic/modules/home/domain/home_grid.dart';
import 'package:mosaic/modules/home/ui/widgets/equal_height_row.dart';
import 'package:mosaic/modules/home/ui/widgets/home_widget_host.dart';
import 'package:mosaic/modules/home/ui/widgets/quick_launch_widget.dart';

/// 现在的时间。测试里换成固定的时间
final homeClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// 首页：问候语 + 日期，下面是各模块的小组件网格（docs/modules/home.md）。
class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  /// 首页自带的「快捷入口」小组件的 id
  static const String quickLaunchId = 'quickLaunch';

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  Timer? _tick;

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  /// 到下一个整点时重建一次（问候语和日期可能变了）
  void _scheduleTick(DateTime now) {
    _tick?.cancel();
    _tick = Timer(nextHour(now).difference(now), () {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final now = ref.watch(homeClockProvider)();
    _scheduleTick(now);

    // 按导航顺序：固定在最上面的（首页自己）先，然后是用户排的顺序
    final modules = ref.watch(enabledModulesProvider);
    final ordered = [
      for (final m in modules)
        if (m.navPin == NavPin.top) m,
      for (final m in modules)
        if (m.navPin != NavPin.top) m,
    ];
    final hasShortcuts = quickLaunchModules(ref).isNotEmpty;
    final entries = [
      for (final m in ordered)
        for (final spec in m.homeWidgets(context))
          // 没有能放进「快捷入口」的模块时，不显示一张空卡片
          if (spec.id != HomePage.quickLaunchId || hasShortcuts) (m, spec),
    ];

    final inset = AppLayout.pageInset(t.formFactor);
    final dock =
        AppLayout.navStyleFor(MediaQuery.sizeOf(context).width) ==
        NavStyle.dock;
    return SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final columns = AppLayout.homeColumnsFor(
            constraints.maxWidth - inset * 2,
          );
          final rows = layoutHomeGrid([
            for (final (_, spec) in entries)
              spec.size == HomeWidgetSize.wide ? 2 : 1,
          ], columns);
          final list = ListView(
            // 内容不满一屏时也能往下拉（下拉打开搜索）
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(inset, inset, inset, AppSpacing.xxl),
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            greetingText(context.l10n, now),
                            style: t.text.largeTitle,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          dateText(context.l10n, now),
                          style: t.text.callout.copyWith(
                            color: t.colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // 手机布局没有工具栏里的搜索框，在这里放一个搜索按钮
                  if (dock)
                    AppIconButton(
                      icon: AppIcons.magnifyingGlass,
                      tooltip: context.l10n.common_search,
                      onPressed: _openSearch,
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.xl),
              if (entries.isEmpty)
                EmptyState(
                  icon: AppIcons.squaresFour,
                  title: context.l10n.home_emptyTitle,
                  message: context.l10n.home_emptyMessage,
                )
              else
                for (var r = 0; r < rows.length; r++) ...[
                  if (r > 0) const SizedBox(height: AppLayout.homeGridGap),
                  EqualHeightRow(
                    columns: columns,
                    gap: AppLayout.homeGridGap,
                    spans: [for (final cell in rows[r]) cell.span],
                    children: [
                      for (final cell in rows[r])
                        HomeWidgetHost(
                          key: ValueKey(
                            '${entries[cell.index].$1.id}.'
                            '${entries[cell.index].$2.id}',
                          ),
                          module: entries[cell.index].$1,
                          spec: entries[cell.index].$2,
                        ),
                    ],
                  ),
                ],
            ],
          );
          return NotificationListener<ScrollNotification>(
            onNotification: _onScroll,
            child: list,
          );
        },
      ),
    );
  }

  void _openSearch() =>
      Actions.invoke(context, const OpenCommandPaletteIntent());

  /// 在顶部继续往下拉了多少（安卓是「拉不动」的 overscroll，苹果是回弹出来的距离）
  double _pull = 0;
  bool _pulledOpen = false;

  /// 首页往下拉打开搜索（ROADMAP P1-9：手机上在首页下拉）
  bool _onScroll(ScrollNotification n) {
    if (n.depth != 0) return false;
    if (n is ScrollStartNotification) {
      _pull = 0;
      _pulledOpen = false;
    } else if (n is OverscrollNotification &&
        n.dragDetails != null &&
        n.overscroll < 0) {
      _pull -= n.overscroll;
    } else if (n is ScrollUpdateNotification &&
        n.dragDetails != null &&
        n.metrics.pixels < n.metrics.minScrollExtent) {
      _pull = n.metrics.minScrollExtent - n.metrics.pixels;
    }
    if (!_pulledOpen && _pull >= AppLayout.pullToSearchDistance) {
      _pulledOpen = true;
      _openSearch();
    }
    return false;
  }
}
