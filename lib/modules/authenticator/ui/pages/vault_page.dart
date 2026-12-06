import 'dart:async';

import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/empty_state.dart';
import 'package:mosaic/design/components/text_field.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/authenticator/domain/entry_list.dart';
import 'package:mosaic/modules/authenticator/domain/vault_data.dart';
import 'package:mosaic/modules/authenticator/domain/vault_entry.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/vault_controller.dart';
import 'package:mosaic/modules/authenticator/ui/vault_routes.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/entry_row.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/group_filter.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/vault_notice.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/vault_problem_view.dart';

/// 「密码」的首页：搜索框、新建、最近删除，下面是条目列表（常用在上，其余按名字）。
/// 保险库打不开时整页换成说明（[VaultProblemView]）。
class VaultPage extends ConsumerWidget {
  const VaultPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vault = ref.watch(vaultControllerProvider);
    // SafeArea：手机布局下避开底部的 Dock
    return SafeArea(
      child: switch (vault) {
        AsyncData(:final value) when value.data != null => _VaultList(
          data: value.data!,
        ),
        AsyncData(:final value) => VaultProblemView(problem: value.problem),
        AsyncError() => const VaultProblemView(problem: null),
        _ => const SizedBox.expand(),
      },
    );
  }
}

class _VaultList extends StatefulWidget {
  const _VaultList({required this.data});

  final VaultData data;

  @override
  State<_VaultList> createState() => _VaultListState();
}

class _VaultListState extends State<_VaultList> {
  String _query = '';

  /// 选的分组：null 是全部，空字符串是未分组（`filterByGroup`）
  String? _group;

  // 排序、分组只在数据变了时重新算；搜索每次输入都过滤一遍（1000 条也很快）
  VaultData? _sortedFrom;
  List<VaultEntry> _sorted = const [];
  List<String> _groups = const [];
  bool _hasUngrouped = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final l10n = context.l10n;
    final inset = AppLayout.pageInset(t.formFactor);
    if (!identical(_sortedFrom, widget.data)) {
      _sortedFrom = widget.data;
      _sorted = sortEntries(widget.data.active);
      _groups = entryGroups(_sorted);
      _hasUngrouped =
          _groups.isNotEmpty && _sorted.any((e) => e.group.trim().isEmpty);
    }
    // 选的分组没了（最后一条删了、改了分组）：回到全部
    final group = switch (_group) {
      '' when _hasUngrouped => '',
      final g? when _groups.contains(g) => g,
      _ => null,
    };
    final shown = searchEntries(filterByGroup(_sorted, group), _query);
    final hasAny = _sorted.isNotEmpty;

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(inset, inset, inset, AppSpacing.md),
          sliver: SliverToBoxAdapter(
            child: _Header(
              onQuery: (q) => setState(() => _query = q),
              trashCount: widget.data.trash.length,
              groupFilter: _groups.isEmpty
                  ? null
                  : GroupFilterBar(
                      groups: _groups,
                      hasUngrouped: _hasUngrouped,
                      selected: group,
                      onSelected: (g) => setState(() => _group = g),
                    ),
            ),
          ),
        ),
        if (shown.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: hasAny
                ? _NoResults(
                    query: _query.trim(),
                    group: group == null
                        ? null
                        : group.isEmpty
                        ? l10n.authenticator_ungrouped
                        : group,
                    onSearchAll: () => setState(() => _group = null),
                  )
                : EmptyState(
                    icon: AppIcons.key,
                    title: l10n.authenticator_emptyTitle,
                    message: l10n.authenticator_emptyMessage,
                    action: AppButton(
                      label: l10n.authenticator_new,
                      icon: AppIcons.plus,
                      variant: AppButtonVariant.primary,
                      onPressed: () =>
                          unawaited(context.push(VaultRoutes.create)),
                    ),
                  ),
          )
        else
          SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: inset),
            sliver: SliverList.builder(
              itemCount: shown.length,
              itemBuilder: (context, i) =>
                  EntryRow(key: ValueKey(shown[i].id), entry: shown[i]),
            ),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.xxl)),
      ],
    );
  }
}

/// 搜不到：在某个分组里搜时，给一个「搜全部」
class _NoResults extends StatelessWidget {
  const _NoResults({
    required this.query,
    required this.group,
    required this.onSearchAll,
  });

  final String query;

  /// 正在筛选的分组（显示的名字），没有筛选时是 null
  final String? group;
  final VoidCallback onSearchAll;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final g = group;
    if (g == null) {
      return EmptyState(
        icon: AppIcons.magnifyingGlass,
        title: l10n.authenticator_noResults(query),
      );
    }
    return EmptyState(
      icon: AppIcons.magnifyingGlass,
      title: l10n.authenticator_noResultsInGroup(g, query),
      action: AppButton(
        label: l10n.authenticator_searchAllGroups,
        onPressed: onSearchAll,
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.onQuery,
    required this.trashCount,
    required this.groupFilter,
  });

  final ValueChanged<String> onQuery;
  final int trashCount;

  /// 分组筛选；没有分组时是 null
  final Widget? groupFilter;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final l10n = context.l10n;
    final nav = AppLayout.navStyleFor(MediaQuery.sizeOf(context).width);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 电脑上工具栏已经显示了模块名；手机布局没有工具栏，页面自己显示大标题
        if (nav == NavStyle.dock) ...[
          Text(l10n.authenticator_title, style: t.text.largeTitle, maxLines: 1),
          const SizedBox(height: AppSpacing.md),
        ],
        Row(
          children: [
            Expanded(
              child: AppTextField(
                placeholder: l10n.authenticator_searchPlaceholder,
                icon: AppIcons.magnifyingGlass,
                clearable: true,
                onChanged: onQuery,
                textInputAction: TextInputAction.search,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            AppIconButton(
              icon: AppIcons.trash,
              tooltip: trashCount == 0
                  ? l10n.authenticator_trash
                  : l10n.authenticator_trashWithCount(trashCount),
              onPressed: () => unawaited(context.push(VaultRoutes.trash)),
            ),
            const SizedBox(width: AppSpacing.sm),
            AppButton(
              label: l10n.authenticator_new,
              icon: AppIcons.plus,
              variant: AppButtonVariant.primary,
              onPressed: () => unawaited(context.push(VaultRoutes.create)),
            ),
          ],
        ),
        if (groupFilter != null) ...[
          const SizedBox(height: AppSpacing.md),
          groupFilter!,
        ],
        const VaultNotices(),
      ],
    );
  }
}
