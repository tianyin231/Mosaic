import 'package:flutter/widgets.dart';

import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/settings_rows.dart';
import 'package:mosaic/design/components/text_field.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/entry_draft.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/form_parts.dart';

/// 表单里的「其他字段」：每个字段一行名字、一行内容，可以设成「显示成圆点」、可以删。
/// 一个都没有时不画卡片（只有下面的「添加字段」按钮，由表单放）。
class FieldsEditor extends StatefulWidget {
  const FieldsEditor({
    super.key,
    required this.fields,
    required this.onChanged,
  });

  final List<FieldDraft> fields;
  final VoidCallback onChanged;

  @override
  State<FieldsEditor> createState() => _FieldsEditorState();
}

class _FieldsEditorState extends State<FieldsEditor> {
  void _change(VoidCallback change) {
    setState(change);
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (widget.fields.isEmpty) return const SizedBox.shrink();
    return SettingsGroup(
      title: l10n.authenticator_sectionFields,
      children: [
        for (final f in widget.fields)
          FormRow(
            key: ObjectKey(f),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: AppTextField(
                        controller: f.label,
                        placeholder: l10n.authenticator_fieldLabelPlaceholder,
                        onChanged: (_) => widget.onChanged(),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    AppIconButton(
                      icon: AppIcons.eyeSlash,
                      tooltip: l10n.authenticator_fieldHidden,
                      selected: f.hidden,
                      onPressed: () => _change(() => f.hidden = !f.hidden),
                    ),
                    AppIconButton(
                      icon: AppIcons.minus,
                      tooltip: l10n.authenticator_removeField,
                      onPressed: () => _change(() {
                        widget.fields.remove(f);
                        // 输入框这一帧还在用它，画完再释放
                        WidgetsBinding.instance.addPostFrameCallback(
                          (_) => f.dispose(),
                        );
                      }),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                AppTextField(
                  controller: f.value,
                  placeholder: l10n.authenticator_fieldValuePlaceholder,
                  obscureText: f.hidden,
                  sensitive: f.hidden,
                  maxLines: f.hidden ? 1 : null,
                  onChanged: (_) => widget.onChanged(),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
