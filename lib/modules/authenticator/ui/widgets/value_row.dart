import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show SelectableText;

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/settings_rows.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/controls.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/form_parts.dart';

/// 圆点：不管内容多长都显示这么几个（不透露长度）
const _dots = '••••••••';

/// 详情里的一项：上面一行小字（名字），下面是内容；右边是「显示」（[secret] 时）和「复制」。
class ValueRow extends StatelessWidget {
  const ValueRow({
    super.key,
    required this.label,
    required this.value,
    required this.onCopy,
    this.secret = false,
    this.revealed = false,
    this.onToggle,
  });

  final String label;
  final String value;
  final VoidCallback onCopy;

  /// 默认显示成圆点
  final bool secret;
  final bool revealed;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final l10n = context.l10n;
    final pad = SettingsRow.paddingOf(context);
    final hidden = secret && !revealed;
    final minHeight = t.formFactor == FormFactor.mobile
        ? t.density.mobileListRow
        : ControlSizes.settingsRowMinHeight;
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: minHeight),
      child: Padding(
        padding: EdgeInsets.fromLTRB(pad, AppSpacing.sm, pad, AppSpacing.sm),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  FieldLabel(label),
                  const SizedBox(height: AppSpacing.xxs),
                  // 显示出来的密码可以选中；圆点不让读屏读出内容
                  if (hidden)
                    Semantics(
                      label: l10n.authenticator_hiddenValue,
                      excludeSemantics: true,
                      child: Text(_dots, style: t.text.body),
                    )
                  else
                    SelectableText(value, style: t.text.body),
                ],
              ),
            ),
            if (secret) ...[
              const SizedBox(width: AppSpacing.sm),
              AppIconButton(
                icon: revealed ? AppIcons.eyeSlash : AppIcons.eye,
                tooltip: revealed
                    ? l10n.authenticator_hide
                    : l10n.authenticator_show,
                onPressed: onToggle,
              ),
            ],
            const SizedBox(width: AppSpacing.xs),
            AppIconButton(
              icon: AppIcons.copy,
              tooltip: l10n.authenticator_copyWhat(label),
              onPressed: onCopy,
            ),
          ],
        ),
      ),
    );
  }
}

/// 备注：多行，可以选中文字
class NotesRow extends StatelessWidget {
  const NotesRow({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final pad = SettingsRow.paddingOf(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(pad, AppSpacing.md, pad, AppSpacing.md),
      child: SelectableText(text, style: context.tokens.text.body),
    );
  }
}
