import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/sheet.dart';
import 'package:mosaic/design/components/sheet_body.dart';
import 'package:mosaic/design/components/slider.dart';
import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/components/switch.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/design/tokens/typography.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/authenticator/domain/password_generator.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/generator_prefs.dart';

/// 弹出「生成密码」：生成好的密码 + 换一个 + 长度 + 用哪几种字符（模块说明第 2 节）。
///
/// 点「使用这个密码」返回生成的密码，取消返回 null。选项一改就记住，下次照着来。
Future<String?> showGeneratorSheet(BuildContext context) =>
    showAppSheet<String>(
      context,
      builder: (context) => const _GeneratorSheet(),
    );

/// 生成好的密码那一行文字（测试里找它）
const generatedPasswordKey = ValueKey('authenticator.generatedPassword');

class _GeneratorSheet extends ConsumerStatefulWidget {
  const _GeneratorSheet();

  @override
  ConsumerState<_GeneratorSheet> createState() => _GeneratorSheetState();
}

class _GeneratorSheetState extends ConsumerState<_GeneratorSheet> {
  late GeneratorOptions _options = ref.read(generatorOptionsProvider);
  late String _password = _generate();

  String _generate() =>
      generatePassword(_options, ref.read(passwordRandomProvider));

  /// 换成新的选项、重新生成；[save] 为 false 时只改界面（拖滑块的过程中）
  void _apply(GeneratorOptions options, {bool save = true}) {
    if (options.kinds == 0) return;
    if (options != _options) {
      setState(() {
        _options = options;
        _password = _generate();
      });
    }
    if (save) {
      unawaited(ref.read(generatorOptionsProvider.notifier).set(options));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final o = _options;
    // 只剩一种字符时，它的开关关不掉
    bool last(bool on) => on && o.kinds == 1;
    return AppSheetBody(
      title: l10n.authenticator_generate,
      scrollable: true,
      actions: [
        AppButton(
          label: l10n.common_cancel,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          label: l10n.authenticator_usePassword,
          variant: AppButtonVariant.primary,
          onPressed: () => Navigator.of(context).pop(_password),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Preview(
            password: _password,
            onRegenerate: () => setState(() => _password = _generate()),
          ),
          const SizedBox(height: AppSpacing.lg),
          _LengthRow(
            length: o.length,
            onChanged: (n) => _apply(o.copyWith(length: n), save: false),
            onChangeEnd: (n) => _apply(o.copyWith(length: n)),
          ),
          const SizedBox(height: AppSpacing.sm),
          _ToggleRow(
            label: l10n.authenticator_genUpper,
            value: o.upper,
            locked: last(o.upper),
            onChanged: (v) => _apply(o.copyWith(upper: v)),
          ),
          _ToggleRow(
            label: l10n.authenticator_genLower,
            value: o.lower,
            locked: last(o.lower),
            onChanged: (v) => _apply(o.copyWith(lower: v)),
          ),
          _ToggleRow(
            label: l10n.authenticator_genDigits,
            value: o.digits,
            locked: last(o.digits),
            onChanged: (v) => _apply(o.copyWith(digits: v)),
          ),
          _ToggleRow(
            label: l10n.authenticator_genSymbols,
            value: o.symbols,
            locked: last(o.symbols),
            onChanged: (v) => _apply(o.copyWith(symbols: v)),
          ),
          _ToggleRow(
            label: l10n.authenticator_genNoLookalikes,
            description: l10n.authenticator_genNoLookalikesHint,
            value: o.noLookalikes,
            onChanged: (v) => _apply(o.copyWith(noLookalikes: v)),
          ),
          if (o.kinds == 1) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              l10n.authenticator_genKeepOne,
              style: context.tokens.text.caption.copyWith(
                fontWeight: FontWeight.w400,
                color: context.tokens.colors.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 生成好的密码：等宽字体，数字和符号用强调色（`0` 和 `O` 一眼分得出），右边「换一个」
class _Preview extends StatelessWidget {
  const _Preview({required this.password, required this.onRegenerate});

  final String password;
  final VoidCallback onRegenerate;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final base = AppTypography.mono(t.text.headline);
    final accent = base.copyWith(color: t.colors.accentInk);
    return AppSurface(
      radius: t.radii.md,
      color: t.colors.fill,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text.rich(
              key: generatedPasswordKey,
              TextSpan(
                children: [
                  for (final c in password.split(''))
                    TextSpan(text: c, style: _isLetter(c) ? null : accent),
                ],
              ),
              style: base,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          AppIconButton(
            icon: AppIcons.arrowClockwise,
            tooltip: context.l10n.authenticator_regenerate,
            onPressed: onRegenerate,
          ),
        ],
      ),
    );
  }

  static bool _isLetter(String c) =>
      GeneratorChars.upper.contains(c) || GeneratorChars.lower.contains(c);
}

/// 「长度」：名字和位数一行，下面是占满整行的滑块
class _LengthRow extends StatelessWidget {
  const _LengthRow({
    required this.length,
    required this.onChanged,
    required this.onChangeEnd,
  });

  final int length;
  final ValueChanged<int> onChanged;
  final ValueChanged<int> onChangeEnd;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final l10n = context.l10n;
    final style = _labelStyle(t);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(l10n.authenticator_genLength, style: style)),
            ExcludeSemantics(
              child: Text(
                l10n.authenticator_genLengthValue(length),
                style: style.copyWith(
                  color: t.colors.textSecondary,
                  fontFeatures: AppTypography.tabularFigures,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        AppSlider(
          value: length.toDouble(),
          min: GeneratorOptions.minLength.toDouble(),
          max: GeneratorOptions.maxLength.toDouble(),
          step: 1,
          semanticLabel: l10n.authenticator_genLength,
          semanticValue: (v) => l10n.authenticator_genLengthValue(v.round()),
          onChanged: (v) => onChanged(v.round()),
          onChangeEnd: (v) => onChangeEnd(v.round()),
        ),
      ],
    );
  }
}

/// 一个开关：左边名字（和一行说明），右边开关。[locked] 时关不掉（只剩这一种字符）
class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.label,
    this.description,
    required this.value,
    this.locked = false,
    required this.onChanged,
  });

  final String label;
  final String? description;
  final bool value;
  final bool locked;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: _labelStyle(t)),
                if (description != null)
                  Text(
                    description!,
                    style: t.text.caption.copyWith(
                      fontWeight: FontWeight.w400,
                      color: t.colors.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.lg),
          AppSwitch(
            value: value,
            semanticLabel: label,
            onChanged: locked ? null : onChanged,
          ),
        ],
      ),
    );
  }
}

TextStyle _labelStyle(AppTokens t) => t.formFactor == FormFactor.mobile
    ? t.text.body
    : t.text.callout.copyWith(fontWeight: FontWeight.w500);
