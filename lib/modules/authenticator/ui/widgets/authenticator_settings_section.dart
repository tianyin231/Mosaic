import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/segmented_control.dart';
import 'package:mosaic/design/components/settings_rows.dart';
import 'package:mosaic/design/components/switch.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/entry_clipboard.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/vault_lock.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/access_password_sheets.dart';

/// 设置页里的「密码」分区（模块说明第 4 节）：复制后多久清空剪贴板（P6-5）；
/// 访问密码的开关、修改、离开多久重新上锁（P6-9）。开、关、改都要输密码，设置页绕不过锁
class AuthenticatorSettingsSection extends ConsumerWidget {
  const AuthenticatorSettingsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final clearAfter = ref.watch(copyClearAfterProvider);
    final mobile = context.tokens.formFactor == FormFactor.mobile;
    final lock = ref.watch(vaultLockProvider);
    final lockOn = lock.value?.enabled ?? false;
    final relockAfter = ref.watch(relockAfterProvider);
    return SettingsGroup(
      title: l10n.authenticator_title,
      children: [
        SettingsRow(
          label: l10n.authenticator_copyClear,
          description: l10n.authenticator_copyClearHint,
          stacked: mobile,
          trailing: SegmentedControl<CopyClearAfter>(
            segments: [
              AppSegment(
                value: CopyClearAfter.seconds30,
                label: l10n.authenticator_clear30s,
              ),
              AppSegment(
                value: CopyClearAfter.minute1,
                label: l10n.authenticator_clear1m,
              ),
              AppSegment(
                value: CopyClearAfter.never,
                label: l10n.authenticator_clearNever,
              ),
            ],
            selected: clearAfter,
            onChanged: (v) =>
                unawaited(ref.read(copyClearAfterProvider.notifier).set(v)),
          ),
        ),
        SettingsRow(
          label: l10n.authenticator_accessPassword,
          description: l10n.authenticator_accessPasswordHint,
          trailing: AppSwitch(
            value: lockOn,
            semanticLabel: l10n.authenticator_accessPassword,
            // 还在读、读不出时不能改
            onChanged: lock is AsyncData
                ? (on) => unawaited(
                    on
                        ? showSetAccessPasswordSheet(context)
                        : showTurnOffAccessPasswordSheet(context),
                  )
                : null,
          ),
        ),
        if (lockOn) ...[
          SettingsRow(
            label: l10n.authenticator_changeAccessPassword,
            trailing: AppButton(
              label: l10n.authenticator_changeAccessPasswordAction,
              onPressed: () =>
                  unawaited(showChangeAccessPasswordSheet(context)),
            ),
          ),
          SettingsRow(
            label: l10n.authenticator_relockAfter,
            description: l10n.authenticator_relockAfterHint,
            stacked: mobile,
            trailing: SegmentedControl<RelockAfter>(
              segments: [
                AppSegment(
                  value: RelockAfter.minute1,
                  label: l10n.authenticator_relock1m,
                ),
                AppSegment(
                  value: RelockAfter.minutes5,
                  label: l10n.authenticator_relock5m,
                ),
                AppSegment(
                  value: RelockAfter.minutes15,
                  label: l10n.authenticator_relock15m,
                ),
              ],
              selected: relockAfter,
              onChanged: (v) =>
                  unawaited(ref.read(relockAfterProvider.notifier).set(v)),
            ),
          ),
        ],
      ],
    );
  }
}
