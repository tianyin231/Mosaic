import 'package:material_ui/material_ui.dart';

import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/color_picker.dart';
import 'package:mosaic/design/components/sheet.dart';
import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/colors.dart';
import 'package:mosaic/design/tokens/controls.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';

/// 弹出「自定义强调色」：取色器 + 实时预览。点「使用这个颜色」返回选的颜色，取消返回 null。
Future<Color?> showAccentPickerSheet(BuildContext context, Color initial) =>
    showAppSheet<Color>(
      context,
      builder: (context) => _AccentPickerSheet(initial: initial),
    );

class _AccentPickerSheet extends StatefulWidget {
  const _AccentPickerSheet({required this.initial});

  final Color initial;

  @override
  State<_AccentPickerSheet> createState() => _AccentPickerSheetState();
}

class _AccentPickerSheetState extends State<_AccentPickerSheet> {
  late Color _color = widget.initial;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    // 用候选颜色算出按钮、文字的实际颜色（和真正换上之后一样，包括深色模式下的提亮、对比度调整）
    final preview = AppColors.resolve(
      brightness: Theme.of(context).brightness,
      accent: _color,
    );
    final sizes = ControlSizes.of(t.formFactor);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(context.l10n.settings_customAccent, style: t.text.title),
        const SizedBox(height: AppSpacing.lg),
        AppColorPicker(
          color: _color,
          onChanged: (c) => setState(() => _color = c),
        ),
        const SizedBox(height: AppSpacing.lg),
        // 预览：强调色按钮 + 强调色文字
        Semantics(
          label: context.l10n.settings_preview,
          child: Row(
            children: [
              AppSurface(
                radius: t.radii.sm,
                color: preview.accentFill,
                child: SizedBox(
                  height: sizes.buttonHeight,
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: sizes.buttonPadding,
                    ),
                    child: Center(
                      widthFactor: 1,
                      child: Text(
                        context.l10n.settings_previewButton,
                        style: t.text.callout.copyWith(
                          fontWeight: FontWeight.w600,
                          color: preview.onAccent,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.lg),
              Text(
                context.l10n.settings_previewAccentText,
                style: t.text.callout.copyWith(
                  fontWeight: FontWeight.w600,
                  color: preview.accentInk,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            AppButton(
              label: context.l10n.common_cancel,
              onPressed: () => Navigator.of(context).pop(),
            ),
            const SizedBox(width: AppSpacing.sm),
            AppButton(
              label: context.l10n.settings_useThisColor,
              variant: AppButtonVariant.primary,
              onPressed: () => Navigator.of(context).pop(_color),
            ),
          ],
        ),
      ],
    );
  }
}
