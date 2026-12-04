import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/page_header.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/authenticator/domain/vault_entry.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/vault_controller.dart';
import 'package:mosaic/modules/authenticator/ui/vault_actions.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/entry_draft.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/entry_form.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/page_frame.dart';

/// 新建或编辑一条：标题栏（取消、完成）+ 表单。[initial] 为 null 是新建。
///
/// 改过内容又要离开（取消、返回键、系统返回手势）时先问「放弃修改？」。
/// 新建时什么都没填不能存；验证码不对时不存，错误显示在验证码下面。
class EntryEditor extends ConsumerStatefulWidget {
  const EntryEditor({
    super.key,
    required this.initial,
    required this.onClose,
    required this.onSaved,
  });

  final VaultEntry? initial;

  /// 不存、离开（已经问过了）
  final VoidCallback onClose;

  /// 存好了（磁盘没写进去时也会调用：内容已经在列表里，列表顶上会提醒重试）
  final ValueChanged<VaultEntry> onSaved;

  @override
  ConsumerState<EntryEditor> createState() => _EntryEditorState();
}

class _EntryEditorState extends ConsumerState<EntryEditor> {
  late final EntryDraft _draft = EntryDraft(widget.initial);
  late bool _empty = _draft.isEmpty;
  bool _saving = false;

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  void _changed() {
    final empty = _draft.isEmpty;
    if (empty != _empty) setState(() => _empty = empty);
  }

  Future<void> _save() async {
    final controller = ref.read(vaultControllerProvider.notifier);
    final entry = _draft.toEntry(widget.initial ?? controller.newEntry());
    if (entry == null) {
      setState(() {}); // 验证码不对：把错误画出来
      return;
    }
    setState(() => _saving = true);
    await controller.saveEntry(entry);
    if (mounted) widget.onSaved(entry);
  }

  Future<void> _cancel() async {
    if (await confirmDiscard(context, dirty: _draft.dirty) && mounted) {
      widget.onClose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isNew = widget.initial == null;
    final canSave = !_saving && !(isNew && _empty);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_cancel());
      },
      child: VaultPageFrame(
        header: AppPageHeader(
          title: isNew
              ? l10n.authenticator_newTitle
              : l10n.authenticator_editTitle,
          actions: [
            AppButton(
              label: l10n.common_cancel,
              onPressed: () => unawaited(_cancel()),
            ),
            AppButton(
              label: l10n.authenticator_done,
              variant: AppButtonVariant.primary,
              onPressed: canSave ? () => unawaited(_save()) : null,
            ),
          ],
        ),
        children: [
          EntryForm(
            draft: _draft,
            newId: ref.read(vaultControllerProvider.notifier).newId,
            onChanged: _changed,
            autofocus: isNew,
          ),
        ],
      ),
    );
  }
}
