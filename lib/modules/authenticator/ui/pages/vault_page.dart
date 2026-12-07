import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/controls.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/motion.dart';
import 'package:mosaic/modules/authenticator/domain/vault_data.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/vault_controller.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/vault_selection.dart';
import 'package:mosaic/modules/authenticator/ui/vault_routes.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/entry_pane.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/vault_list.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/vault_problem_view.dart';

/// 「密码」的首页（`/authenticator`）。保险库打不开时整页换成说明（[VaultProblemView]）。
///
/// 页面够宽（[isVaultTwoPane]）时分两栏：左边列表，右边选中的那一条（详情、原地编辑）；
/// 窄的时候只有列表，点一条推入条目页（DESIGN 第 9 节）。还没有任何条目时不分栏。
class VaultPage extends ConsumerStatefulWidget {
  const VaultPage({super.key});

  @override
  ConsumerState<VaultPage> createState() => _VaultPageState();
}

class _VaultPageState extends ConsumerState<VaultPage> {
  // 窗口拖宽拖窄、一栏两栏切换时，列表（搜索词、分组）和右边（没存的编辑）都不丢
  final _listKey = GlobalKey();
  GlobalKey _paneKey = GlobalKey();
  String? _paneFor;

  /// 右边正在编辑：左边的列表点不了（先「完成」或「取消」，免得没存的内容丢了）
  bool _paneEditing = false;

  @override
  Widget build(BuildContext context) {
    final vault = ref.watch(vaultControllerProvider);
    // SafeArea：手机布局下避开底部的 Dock
    return SafeArea(
      child: switch (vault) {
        AsyncData(:final value) when value.data != null => _body(value.data!),
        AsyncData(:final value) => VaultProblemView(problem: value.problem),
        AsyncError() => const VaultProblemView(problem: null),
        _ => const SizedBox.expand(),
      },
    );
  }

  /// 命令面板要打开一条（[vaultOpenRequestProvider]）：排版完了再打开（推页面不能在 build 里做）
  void _handleOpenRequest(String id, bool twoPane) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || ref.read(vaultOpenRequestProvider) != id) return;
      ref.read(vaultOpenRequestProvider.notifier).clear();
      _open(id, twoPane: twoPane);
    });
  }

  void _open(String id, {required bool twoPane}) {
    // 窄的时候也记下来：窗口拖宽后回到列表，右边就是它
    ref.read(vaultSelectionProvider.notifier).select(id);
    if (!twoPane) unawaited(context.push(VaultRoutes.entry(id)));
  }

  Widget _body(VaultData data) {
    final selected = ref.watch(vaultSelectionProvider);
    final openRequest = ref.watch(vaultOpenRequestProvider);
    final found = selected == null ? null : data.byId(selected);
    final selectedId = found == null || found.isDeleted ? null : selected;
    if (selectedId != _paneFor) {
      _paneFor = selectedId;
      _paneKey = GlobalKey(); // 换了一条：右边从详情重新开始
    }
    final pane = selectedId == null
        ? null
        : EntryPane(
            key: _paneKey,
            id: selectedId,
            inPane: true,
            onEditingChanged: (v) => setState(() => _paneEditing = v),
          );
    final editingPane = _paneEditing ? pane : null;

    return LayoutBuilder(
      builder: (context, constraints) {
        final twoPane =
            isVaultTwoPane(constraints.maxWidth) && data.active.isNotEmpty;
        if (openRequest != null) _handleOpenRequest(openRequest, twoPane);
        final list = _LockedWhile(
          locked: twoPane && editingPane != null,
          child: VaultList(
            key: _listKey,
            data: data,
            selectedId: twoPane ? selectedId : null,
            onOpen: (id) => _open(id, twoPane: twoPane),
          ),
        );
        if (twoPane) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(width: AppLayout.listPaneWidth, child: list),
              SizedBox(
                width: 1,
                child: ColoredBox(color: context.tokens.colors.separator),
              ),
              Expanded(child: pane ?? const NoSelection()),
            ],
          );
        }
        // 右边正在编辑时窗口拖窄了：编辑占满整个页面，编辑完再回到列表
        return editingPane ?? list;
      },
    );
  }
}

/// 右边在编辑时，左边的列表变灰、点不了、键盘也进不去
class _LockedWhile extends StatelessWidget {
  const _LockedWhile({required this.locked, required this.child});

  final bool locked;
  final Widget child;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: locked,
    child: ExcludeFocus(
      excluding: locked,
      child: AnimatedOpacity(
        opacity: locked ? ControlSizes.disabledOpacity : 1,
        duration: AppMotion.standard,
        child: child,
      ),
    ),
  );
}
