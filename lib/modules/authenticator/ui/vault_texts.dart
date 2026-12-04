import 'package:flutter/widgets.dart';

import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/authenticator/data/vault_store.dart';
import 'package:mosaic/modules/authenticator/domain/entry_list.dart';
import 'package:mosaic/modules/authenticator/domain/otp_problem.dart';
import 'package:mosaic/modules/authenticator/domain/vault_entry.dart';

/// 条目显示的名字（都空着时是「未命名」）
String entryTitle(BuildContext context, VaultEntry e) =>
    entryDisplayTitle(e) ?? context.l10n.authenticator_untitled;

/// 验证码分成两半显示：`123 456`、`1234 5678`（好读、好抄）
String formatOtpCode(String code) {
  final half = code.length ~/ 2;
  return '${code.substring(0, half)} ${code.substring(half)}';
}

/// 验证码设置哪里不对，说给用户听
String otpProblemText(BuildContext context, OtpProblem p) {
  final l10n = context.l10n;
  return switch (p) {
    OtpProblem.secretEmpty => l10n.authenticator_otpSecretEmpty,
    OtpProblem.secretInvalidChars => l10n.authenticator_otpSecretInvalidChars,
    OtpProblem.secretBadLength => l10n.authenticator_otpSecretBadLength,
    OtpProblem.secretBadEnding => l10n.authenticator_otpSecretBadEnding,
    OtpProblem.secretTooShort => l10n.authenticator_otpSecretTooShort,
    OtpProblem.unsupportedAlgorithm =>
      l10n.authenticator_otpUnsupportedAlgorithm,
    OtpProblem.unsupportedDigits => l10n.authenticator_otpUnsupportedDigits,
    OtpProblem.unsupportedPeriod => l10n.authenticator_otpUnsupportedPeriod,
    OtpProblem.notTotpLink => l10n.authenticator_otpNotTotpLink,
  };
}

/// 保险库打不开时的标题和说明
({String title, String message}) vaultProblemTexts(
  BuildContext context,
  VaultProblem p,
) {
  final l10n = context.l10n;
  return switch (p) {
    VaultProblem.keyMissing => (
      title: l10n.authenticator_problemKeyMissingTitle,
      message: l10n.authenticator_problemKeyMissingMessage,
    ),
    VaultProblem.unreadable => (
      title: l10n.authenticator_problemUnreadableTitle,
      message: l10n.authenticator_problemUnreadableMessage,
    ),
    VaultProblem.damaged => (
      title: l10n.authenticator_problemDamagedTitle,
      message: l10n.authenticator_problemDamagedMessage,
    ),
    VaultProblem.tooNew => (
      title: l10n.authenticator_problemTooNewTitle,
      message: l10n.authenticator_problemTooNewMessage,
    ),
    VaultProblem.keyStoreFailed => (
      title: l10n.authenticator_problemKeyStoreTitle,
      message: l10n.authenticator_problemKeyStoreMessage,
    ),
  };
}
