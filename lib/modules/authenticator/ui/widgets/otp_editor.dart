import 'package:flutter/widgets.dart';

import 'package:mosaic/core/platform/form_factor.dart';

import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/segmented_control.dart';
import 'package:mosaic/design/components/settings_rows.dart';
import 'package:mosaic/design/components/text_field.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/authenticator/domain/otp_uri.dart';
import 'package:mosaic/modules/authenticator/domain/totp.dart';
import 'package:mosaic/modules/authenticator/ui/vault_texts.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/entry_draft.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/form_parts.dart';

/// 表单里的「验证码」卡片：密钥（或验证链接）、高级参数、去掉验证码。
///
/// 粘贴了验证链接就马上换成密钥、填好参数，并把链接里的服务名、账号交给 [onLink]
/// （名称、用户名还空着时填进去）。
class OtpEditor extends StatefulWidget {
  const OtpEditor({
    super.key,
    required this.draft,
    required this.onRemove,
    required this.onLink,
    required this.onChanged,
  });

  final OtpDraft draft;
  final VoidCallback onRemove;
  final ValueChanged<OtpUri> onLink;
  final VoidCallback onChanged;

  @override
  State<OtpEditor> createState() => _OtpEditorState();
}

class _OtpEditorState extends State<OtpEditor> {
  void _secretChanged(String _) {
    final d = widget.draft;
    d.error = null;
    d.filledFromLink = false;
    final link = d.applyLinkIfAny();
    if (link != null) widget.onLink(link);
    setState(() {});
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final d = widget.draft;
    final error = d.error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsGroup(
          title: l10n.authenticator_fieldOtp,
          children: [
            FormRow(
              below: error != null
                  ? FormMessage(otpProblemText(context, error), error: true)
                  : d.filledFromLink
                  ? FormMessage(l10n.authenticator_otpFromLink)
                  : null,
              child: AppTextField(
                controller: d.secret,
                placeholder: l10n.authenticator_otpSecretPlaceholder,
                icon: AppIcons.lockKey,
                sensitive: true,
                onChanged: _secretChanged,
              ),
            ),
            if (d.showAdvanced) ..._advanced(context, d),
          ],
        ),
        FormActions(
          children: [
            if (!d.showAdvanced)
              AppButton(
                label: l10n.authenticator_otpAdvanced,
                icon: AppIcons.slidersHorizontal,
                variant: AppButtonVariant.plain,
                onPressed: () => setState(() => d.showAdvanced = true),
              ),
            AppButton(
              label: l10n.authenticator_removeOtp,
              icon: AppIcons.minus,
              variant: AppButtonVariant.plain,
              onPressed: widget.onRemove,
            ),
          ],
        ),
      ],
    );
  }

  List<Widget> _advanced(BuildContext context, OtpDraft d) {
    final l10n = context.l10n;
    // 手机上一行放不下名字和三段的选择：选择放到名字下面、占满整行
    final mobile = context.tokens.formFactor == FormFactor.mobile;
    void changed(VoidCallback change) {
      setState(() {
        change();
        d.error = null;
      });
      widget.onChanged();
    }

    return [
      SettingsRow(
        label: l10n.authenticator_otpAlgorithm,
        stacked: mobile,
        trailing: SegmentedControl<OtpAlgorithm>(
          expand: mobile,
          segments: [
            for (final a in OtpAlgorithm.values)
              AppSegment(value: a, label: a.label),
          ],
          selected: d.algorithm,
          onChanged: (a) => changed(() => d.algorithm = a),
        ),
      ),
      SettingsRow(
        label: l10n.authenticator_otpDigits,
        stacked: mobile,
        trailing: SegmentedControl<int>(
          expand: mobile,
          segments: [
            for (final n in supportedOtpDigits)
              AppSegment(value: n, label: '$n'),
          ],
          selected: d.digits,
          onChanged: (n) => changed(() => d.digits = n),
        ),
      ),
      FormRow(
        label: l10n.authenticator_otpPeriod,
        child: AppTextField(
          controller: d.period,
          keyboardType: TextInputType.number,
          onChanged: (_) => changed(() {}),
        ),
      ),
    ];
  }
}
