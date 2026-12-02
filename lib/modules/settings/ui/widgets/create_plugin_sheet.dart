import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'package:mosaic/core/module/plugin_manager.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/sheet_body.dart';
import 'package:mosaic/design/components/text_field.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';

/// 新建插件时填的
@immutable
class PluginDraft {
  const PluginDraft({required this.name, required this.id});

  final String name;
  final String id;
}

/// 新建插件（P4-5b）：填名字和 id。点「选位置…」时检查，没问题就返回 [PluginDraft]
class CreatePluginSheet extends StatefulWidget {
  const CreatePluginSheet({super.key, required this.isTaken});

  /// 这个 id 是不是已经有插件在用（自带的、装好的）
  final bool Function(String id) isTaken;

  @override
  State<CreatePluginSheet> createState() => _CreatePluginSheetState();
}

class _CreatePluginSheetState extends State<CreatePluginSheet> {
  final _name = TextEditingController();
  final _id = TextEditingController();
  String? _nameError;
  String? _idError;

  @override
  void dispose() {
    _name.dispose();
    _id.dispose();
    super.dispose();
  }

  void _submit() {
    final l10n = context.l10n;
    final name = _name.text.trim();
    final id = _id.text.trim();
    setState(() {
      _nameError = name.isEmpty ? l10n.settings_pluginCreateNameMissing : null;
      _idError = !pluginIdPattern.hasMatch(id)
          ? l10n.settings_pluginCreateIdInvalid
          : widget.isTaken(id)
          ? l10n.settings_pluginCreateIdTaken(id)
          : null;
    });
    if (_nameError == null && _idError == null) {
      Navigator.of(context).pop(PluginDraft(name: name, id: id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AppSheetBody(
      title: l10n.settings_pluginCreateTitle,
      message: l10n.settings_pluginCreateMessage,
      actions: [
        AppButton(
          label: l10n.common_cancel,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          label: l10n.settings_pluginCreatePick,
          variant: AppButtonVariant.primary,
          onPressed: _submit,
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Field(
            label: l10n.settings_pluginCreateName,
            error: _nameError,
            child: AppTextField(
              controller: _name,
              placeholder: l10n.settings_pluginCreateNameHint,
              autofocus: true,
              textInputAction: TextInputAction.next,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          _Field(
            label: l10n.settings_pluginCreateId,
            hint: l10n.settings_pluginCreateIdRule,
            error: _idError,
            child: AppTextField(
              controller: _id,
              placeholder: l10n.settings_pluginCreateIdHint,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
            ),
          ),
        ],
      ),
    );
  }
}

/// 一个输入框：上面是名字，下面是说明或者哪里不对（红字）
class _Field extends StatelessWidget {
  const _Field({
    required this.label,
    required this.child,
    this.hint,
    this.error,
  });

  final String label;
  final String? hint;
  final String? error;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final note = error ?? hint;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: t.text.headline),
        const SizedBox(height: AppSpacing.xs),
        child,
        if (note != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            note,
            style: t.text.caption.copyWith(
              fontWeight: FontWeight.w400,
              color: error != null
                  ? t.colors.dangerInk
                  : t.colors.textSecondary,
            ),
          ),
        ],
      ],
    );
  }
}
