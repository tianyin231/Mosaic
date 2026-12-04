import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/design/components/progress.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/controls.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/design/tokens/typography.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/authenticator/domain/totp.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/otp_now.dart';
import 'package:mosaic/modules/authenticator/ui/vault_texts.dart';

/// 最后几秒验证码变色（模块说明第 2 节）
const otpUrgentSeconds = 5;

/// 现在的验证码 + 倒计时环，每秒刷新（只有它自己重画）。最后 5 秒变成红色。
///
/// [large] 用在详情页（大字，环里显示剩几秒）；默认是列表里的小号。
class OtpCode extends ConsumerWidget {
  const OtpCode({super.key, required this.otp, this.large = false});

  final OtpParams otp;
  final bool large;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final c = t.colors;
    final now = ref.watch(otpNowProvider);
    final code = totpCode(otp, now);
    final left = totpSecondsLeft(otp, now);
    final urgent = left <= otpUrgentSeconds;
    final base = large ? t.text.largeTitle : t.text.headline;
    final ring = large
        ? ControlSizes.countdownRingLarge
        : ControlSizes.countdownRingSmall;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          formatOtpCode(code),
          style: base.copyWith(
            color: urgent ? c.dangerInk : c.textPrimary,
            fontFeatures: AppTypography.tabularFigures,
          ),
        ),
        SizedBox(width: large ? AppSpacing.md : AppSpacing.sm),
        AppProgressRing(
          value: left / otp.period,
          size: ring,
          stroke: large
              ? ControlSizes.countdownRingLargeStroke
              : ControlSizes.countdownRingSmallStroke,
          color: urgent ? c.danger : null,
          semanticLabel: context.l10n.authenticator_otpSecondsLeft(left),
          child: large
              ? Text(
                  '$left',
                  style: t.text.caption.copyWith(
                    color: c.textSecondary,
                    fontFeatures: AppTypography.tabularFigures,
                    height: 1,
                  ),
                )
              : null,
        ),
      ],
    );
  }
}
