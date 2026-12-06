import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/platform/shortcuts.dart';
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
/// 改过内容又要离开（取消、返回键、系统返回手势、Esc）时先问「放弃修改？」。
/// 新建时什么都没填不能存；验证码不对时不存，错误显示在验证码下面。
/// 电脑上 Ctrl+S（苹果 ⌘S）是「完成」，Esc 是「取消」。
class EntryEditor extends ConsumerStatefulWidget {
  const EntryEditor({
    super.key,
    required this.initial,
    required this.onClose,
    required this.onSaved,
    this.showBack = true,
  });

  final VaultEntry? initial;

  /// 不存、离开（已经问过了）
  final VoidCallback onClose;

  /// 存好了（磁盘没写进去时也会调用：内容已经在列表里，列表顶上会提醒重试）
  final ValueChanged<VaultEntry> onSaved;

  /// 宽屏两栏的右边是 false：不放返回按钮
  final bool showBack;

  @override
  ConsumerState<EntryEditor> createState() => _EntryEditorState();
}

class _EntryEditorState extends ConsumerState<EntryEditor> {
  late final EntryDraft _draft = EntryDraft(widget.initial);
  late bool _empty = _draft.isEmpty;
  bool _saving = false;

  // 快捷键要焦点在表单里才收得到。表单自成一个焦点范围：电脑上点了输入框外面，
  // 焦点退回这里，不会跑到外面去（跑出去 Ctrl+S、Esc 就没反应了）
  final FocusScopeNode _scope = FocusScopeNode(debugLabel: 'EntryEditor');

  @override
  void initState() {
    super.initState();
    // 编辑时一打开就把焦点放进来（新建时名称框自己会拿焦点）
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_scope.hasFocus) _scope.requestFocus();
    });
  }

  @override
  void dispose() {
    _scope.dispose();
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
    final isNew = widget.initial == null;
    final canSave = !_saving && !(isNew && _empty);
    void save() {
      if (canSave) unawaited(_save());
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_cancel());
      },
      child: CallbackShortcuts(
        bindings: {
          AppShortcuts.primary(LogicalKeyboardKey.keyS): save,
          const SingleActivator(LogicalKeyboardKey.escape): () =>
              unawaited(_cancel()),
        },
        child: FocusScope(node: _scope, child: _frame(context, save, canSave)),
      ),
    );
  }

  Widget _frame(BuildContext context, VoidCallback save, bool canSave) {
    final l10n = context.l10n;
    final isNew = widget.initial == null;
    return VaultPageFrame(
      header: AppPageHeader(
        title: isNew
            ? l10n.authenticator_newTitle
            : l10n.authenticator_editTitle,
        showBack: widget.showBack,
        actions: [
          AppButton(
            label: l10n.common_cancel,
            onPressed: () => unawaited(_cancel()),
          ),
          AppButton(
            label: l10n.authenticator_done,
            variant: AppButtonVariant.primary,
            onPressed: canSave ? save : null,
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
    );
  }
}
