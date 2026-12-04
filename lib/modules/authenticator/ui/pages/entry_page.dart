import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/design/components/empty_state.dart';
import 'package:mosaic/design/components/page_header.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/authenticator/domain/vault_entry.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/vault_controller.dart';
import 'package:mosaic/modules/authenticator/ui/vault_actions.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/entry_detail.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/entry_editor.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/page_frame.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/vault_problem_view.dart';

/// 一个条目（`/authenticator/entry?id=`）：详情；点「编辑」原地变成表单（不跳页），「完成」存好变回详情。
class EntryPage extends ConsumerStatefulWidget {
  const EntryPage({super.key, required this.id});

  final String id;

  @override
  ConsumerState<EntryPage> createState() => _EntryPageState();
}

class _EntryPageState extends ConsumerState<EntryPage> {
  bool _editing = false;

  // 删除后页面正在退出：继续显示删除前的样子（不闪「已经不在了」）
  bool _leaving = false;
  VaultEntry? _last;

  @override
  Widget build(BuildContext context) {
    final vault = ref.watch(vaultControllerProvider);
    final value = vault.value;
    if (value != null && value.data == null) {
      return SafeArea(child: VaultProblemView(problem: value.problem));
    }
    if (vault is AsyncError) {
      return const SafeArea(child: VaultProblemView(problem: null));
    }
    if (value == null) return const SizedBox.expand();

    final found = value.data!.byId(widget.id);
    final active = found == null || found.isDeleted ? null : found;
    if (active != null) _last = active;
    final entry = _leaving ? _last : active;
    if (entry == null) return const _NotFound();

    if (_editing) {
      return EntryEditor(
        key: ValueKey('edit-${entry.id}'),
        initial: entry,
        onClose: () => setState(() => _editing = false),
        onSaved: (_) => setState(() => _editing = false),
      );
    }
    return EntryDetail(
      entry: entry,
      onEdit: () => setState(() => _editing = true),
      onDelete: () {
        setState(() => _leaving = true);
        unawaited(deleteEntry(context, ref, entry.id, thenPop: true));
      },
    );
  }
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
