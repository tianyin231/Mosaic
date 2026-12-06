import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/segmented_control.dart';
import 'package:mosaic/design/components/settings_rows.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/entry_clipboard.dart';

/// 设置页里的「密码」分区：复制后多久清空剪贴板（模块说明第 4 节）。App 锁到 P6-9 再加
class AuthenticatorSettingsSection extends ConsumerWidget {
  const AuthenticatorSettingsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final clearAfter = ref.watch(copyClearAfterProvider);
    return SettingsGroup(
      title: l10n.authenticator_title,
      children: [
        SettingsRow(
          label: l10n.authenticator_copyClear,
          description: l10n.authenticator_copyClearHint,
          stacked: context.tokens.formFactor == FormFactor.mobile,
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
      ],
    );
  }
}
