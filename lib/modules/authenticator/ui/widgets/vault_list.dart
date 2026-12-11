import 'dart:async';

import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/context_menu.dart';
import 'package:mosaic/design/components/empty_state.dart';
import 'package:mosaic/design/components/page_header.dart';
import 'package:mosaic/design/components/text_field.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/authenticator/domain/entry_list.dart';
import 'package:mosaic/modules/authenticator/domain/vault_data.dart';
import 'package:mosaic/modules/authenticator/domain/vault_entry.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/vault_lock.dart';
import 'package:mosaic/modules/authenticator/ui/vault_routes.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/entry_row.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/group_filter.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/vault_notice.dart';

/// 「密码」的列表：搜索框、新建、最近删除、分组筛选，下面是条目（常用在上，其余按名字）。
///
/// 手机、窄窗口里占满整个页面；宽屏两栏时在左边。点一条调用 [onOpen]。
class VaultList extends StatefulWidget {
  const VaultList({
    super.key,
    required this.data,
    required this.onOpen,
    this.selectedId,
  });

  final VaultData data;
  final ValueChanged<String> onOpen;

  /// 宽屏两栏时右边显示的那一条，在列表里标成选中
  final String? selectedId;

  @override
  State<VaultList> createState() => _VaultListState();
}

class _VaultListState extends State<VaultList> {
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
              entryCount: _sorted.length,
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
                    action: Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      alignment: WrapAlignment.center,
                      children: [
                        AppButton(
                          label: l10n.authenticator_new,
                          icon: AppIcons.plus,
                          variant: AppButtonVariant.primary,
                          onPressed: () =>
                              unawaited(context.push(VaultRoutes.create)),
                        ),
                        // 换了设备、重装了系统：从备份恢复
                        AppButton(
                          label: l10n.authenticator_restoreFromBackup,
                          icon: AppIcons.uploadSimple,
                          onPressed: () =>
                              unawaited(context.push(VaultRoutes.backup)),
                        ),
                      ],
                    ),
                  ),
          )
        else
          SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: inset),
            sliver: SliverList.builder(
              itemCount: shown.length,
              itemBuilder: (context, i) {
                final id = shown[i].id;
                return EntryRow(
                  key: ValueKey(id),
                  entry: shown[i],
                  selected: id == widget.selectedId,
                  onOpen: () => widget.onOpen(id),
                );
              },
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

class _Header extends ConsumerStatefulWidget {
  const _Header({
    required this.onQuery,
    required this.entryCount,
    required this.trashCount,
    required this.groupFilter,
  });

  final ValueChanged<String> onQuery;

  /// 一共几条（不算最近删除的）
  final int entryCount;
  final int trashCount;

  /// 分组筛选；没有分组时是 null
  final Widget? groupFilter;

  @override
  ConsumerState<_Header> createState() => _HeaderState();
}

/// 顶上：大标题「密码」+ 一共几条，右边几个按钮；下面一行搜索框，再下面分组和提醒。
/// 搜索框在窄的地方（手机、电脑两栏的左栏）占满一行，宽的地方和音乐页一样最宽 340。
///
/// 手机上按钮大（44），「导入导出」「最近删除」收进「⋯」：不然设了访问密码、多一个「上锁」时，
/// 标题「密码」会被挤成「密…」（UI-7）
class _HeaderState extends ConsumerState<_Header> {
  /// 拖宽拖窄时搜索框外面包的不一样：靠它带着输入的字和焦点一起挪过去
  final _searchKey = GlobalKey(debugLabel: 'vaultSearch');

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final trashCount = widget.trashCount;
    final groupFilter = widget.groupFilter;
    final lockOn = ref.watch(
      vaultLockProvider.select((v) => v.value?.enabled ?? false),
    );
    final mobile = context.tokens.formFactor == FormFactor.mobile;
    final trashLabel = trashCount == 0
        ? l10n.authenticator_trash
        : l10n.authenticator_trashWithCount(trashCount);
    final search = AppTextField(
      key: _searchKey,
      placeholder: l10n.authenticator_searchPlaceholder,
      icon: AppIcons.magnifyingGlass,
      clearable: true,
      onChanged: widget.onQuery,
      textInputAction: TextInputAction.search,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < AppLayout.compactContentWidth;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppPageHeader.large(
              title: l10n.authenticator_title,
              subtitle: l10n.authenticator_entryCount(widget.entryCount),
              actions: [
                // 设了访问密码时：马上锁上（P6-9）
                if (lockOn)
                  AppIconButton(
                    icon: AppIcons.lockSimple,
                    tooltip: l10n.authenticator_lockNow,
                    onPressed: ref.read(vaultLockProvider.notifier).lock,
                  ),
                if (mobile)
                  Builder(
                    builder: (context) => AppIconButton(
                      icon: AppIcons.dotsThree,
                      tooltip: l10n.authenticator_more,
                      onPressed: () =>
                          unawaited(_showMore(context, trashLabel)),
                    ),
                  )
                else ...[
                  AppIconButton(
                    icon: AppIcons.database,
                    tooltip: l10n.authenticator_backup,
                    onPressed: () =>
                        unawaited(context.push(VaultRoutes.backup)),
                  ),
                  AppIconButton(
                    icon: AppIcons.trash,
                    tooltip: trashLabel,
                    onPressed: () => unawaited(context.push(VaultRoutes.trash)),
                  ),
                ],
                AppButton(
                  label: l10n.authenticator_new,
                  icon: AppIcons.plus,
                  variant: AppButtonVariant.primary,
                  onPressed: () => unawaited(context.push(VaultRoutes.create)),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            if (compact)
              search
            else
              Align(
                alignment: Alignment.centerLeft,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppLayout.toolbarSearchWidth,
                  ),
                  child: search,
                ),
              ),
            if (groupFilter != null) ...[
              const SizedBox(height: AppSpacing.md),
              groupFilter,
            ],
            const VaultNotices(),
          ],
        );
      },
    );
  }

  /// 手机上的「⋯」：导入导出、最近删除
  Future<void> _showMore(BuildContext buttonContext, String trashLabel) {
    final l10n = buttonContext.l10n;
    final box = buttonContext.findRenderObject()! as RenderBox;
    return showAppMenu(
      buttonContext,
      position: box.localToGlobal(Offset(0, box.size.height)),
      entries: [
        AppMenuItem(
          label: l10n.authenticator_backup,
          icon: AppIcons.database,
          onSelected: () => unawaited(context.push(VaultRoutes.backup)),
        ),
        AppMenuItem(
          label: trashLabel,
          icon: AppIcons.trash,
          onSelected: () => unawaited(context.push(VaultRoutes.trash)),
        ),
      ],
    );
  }
}
