import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/platform/storage_access.dart';
import 'package:mosaic/core/platform/platform_info.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/settings_rows.dart';
import 'package:mosaic/design/components/switch.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/files/ui/controllers/files_prefs.dart';
import 'package:mosaic/modules/files/ui/controllers/places_providers.dart';

/// 设置页里的「文件」分区：显示隐藏文件、清空最近、安卓的权限状态（docs/modules/files.md 第 4 节）
class FilesSettingsSection extends ConsumerWidget {
  const FilesSettingsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final prefs = ref.watch(filesPrefsProvider);
    final ctl = ref.read(filesPrefsProvider.notifier);
    final access = PlatformInfo.isAndroid
        ? ref.watch(storageAccessStatusProvider).value
        : null;
    return SettingsGroup(
      title: l10n.files_title,
      children: [
        SettingsRow(
          label: l10n.files_showHidden,
          description: l10n.files_showHiddenHint,
          trailing: AppSwitch(
            value: prefs.showHidden,
            semanticLabel: l10n.files_showHidden,
            onChanged: (v) => unawaited(ctl.setShowHidden(v)),
          ),
        ),
        // 名字和按钮不写同一句话（UI-8）
        SettingsRow(
          label: l10n.files_settingsRecent,
          description: l10n.files_settingsRecentHint,
          trailing: AppButton(
            label: l10n.files_settingsClear,
            icon: AppIcons.trash,
            onPressed: prefs.recent.isEmpty
                ? null
                : () => unawaited(ctl.clearRecent()),
          ),
        ),
        if (access != null)
          SettingsRow(
            label: l10n.files_permissionStatus,
            value: access == StorageAccess.granted
                ? l10n.files_permissionOn
                : l10n.files_permissionOff,
            trailing: access == StorageAccess.granted
                ? null
                : AppButton(
                    label: l10n.files_permissionGrant,
                    icon: AppIcons.arrowSquareOut,
                    onPressed: () async {
                      await ref.read(storageAccessProvider).request();
                      ref.invalidate(storageAccessStatusProvider);
                    },
                  ),
          ),
      ],
    );
  }
}
