import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/design/components/empty_state.dart';
import 'package:mosaic/design/components/page_header.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/authenticator/domain/vault_entry.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/vault_controller.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/vault_selection.dart';
import 'package:mosaic/modules/authenticator/ui/vault_actions.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/entry_detail.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/entry_editor.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/page_frame.dart';

/// 一个条目：详情；点「编辑」原地变成表单（不跳页），「完成」存好变回详情。
///
/// 条目页（手机、窄窗口推进来的）和宽屏两栏的右边（[inPane]）都用它。两边的区别：
/// 右边没有返回按钮；删除后不关页面，改成什么都没选；条目不在了显示「选一条」。
/// 调用前保险库已经打开了（打不开的说明页由外面处理）。
class EntryPane extends ConsumerStatefulWidget {
  const EntryPane({
    super.key,
    required this.id,
    this.inPane = false,
    this.onEditingChanged,
  });

  final String id;
  final bool inPane;

  /// 开始、结束编辑时调用（两栏里编辑时，左边的列表点不了）
  final ValueChanged<bool>? onEditingChanged;

  @override
  ConsumerState<EntryPane> createState() => _EntryPaneState();
}

class _EntryPaneState extends ConsumerState<EntryPane> {
  bool _editing = false;

  // 条目页里删除后页面正在退出：继续显示删除前的样子（不闪「已经不在了」）
  bool _leaving = false;
  VaultEntry? _last;

  void _setEditing(bool editing) {
    setState(() => _editing = editing);
    widget.onEditingChanged?.call(editing);
  }

  void _delete(String id) {
    if (widget.inPane) {
      ref.read(vaultSelectionProvider.notifier).select(null);
      unawaited(deleteEntry(context, ref, id));
    } else {
      setState(() => _leaving = true);
      unawaited(deleteEntry(context, ref, id, thenPop: true));
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(vaultControllerProvider).value?.data;
    final found = data?.byId(widget.id);
    final active = found == null || found.isDeleted ? null : found;
    if (active != null) _last = active;
    final entry = _leaving ? _last : active;
    if (entry == null) {
      return widget.inPane ? const NoSelection() : const _NotFound();
    }

    if (_editing) {
      return EntryEditor(
        key: ValueKey('edit-${entry.id}'),
        initial: entry,
        showBack: !widget.inPane,
        onClose: () => _setEditing(false),
        onSaved: (_) => _setEditing(false),
      );
    }
    return EntryDetail(
      entry: entry,
      showBack: !widget.inPane,
      onEdit: () => _setEditing(true),
      onDelete: () => _delete(entry.id),
    );
  }
}

/// 两栏右边什么都没选（或选的那条不在了）
class NoSelection extends StatelessWidget {
  const NoSelection({super.key});

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Center(
      child: EmptyState(
        icon: AppIcons.key,
        title: context.l10n.authenticator_noSelection,
      ),
    ),
  );
}

class _NotFound extends StatelessWidget {
  const _NotFound();

  @override
  Widget build(BuildContext context) => VaultPageFrame(
    header: AppPageHeader(title: context.l10n.authenticator_title),
    children: [
      EmptyState(
        icon: AppIcons.key,
        title: context.l10n.authenticator_notFound,
      ),
    ],
  );
}
