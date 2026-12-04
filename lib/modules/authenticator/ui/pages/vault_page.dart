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

  // 排序只在数据变了时重新算；搜索每次输入都过滤一遍（1000 条也很快）
  VaultData? _sortedFrom;
  List<VaultEntry> _sorted = const [];

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final l10n = context.l10n;
    final inset = AppLayout.pageInset(t.formFactor);
    if (!identical(_sortedFrom, widget.data)) {
      _sortedFrom = widget.data;
      _sorted = sortEntries(widget.data.active);
    }
    final shown = searchEntries(_sorted, _query);
    final hasAny = _sorted.isNotEmpty;

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(inset, inset, inset, AppSpacing.md),
          sliver: SliverToBoxAdapter(
            child: _Header(
              onQuery: (q) => setState(() => _query = q),
              trashCount: widget.data.trash.length,
            ),
          ),
        ),
        if (shown.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: hasAny
                ? EmptyState(
                    icon: AppIcons.magnifyingGlass,
                    title: l10n.authenticator_noResults(_query.trim()),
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

class _Header extends StatelessWidget {
  const _Header({required this.onQuery, required this.trashCount});

  final ValueChanged<String> onQuery;
  final int trashCount;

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
        const VaultNotices(),
      ],
    );
  }
}
