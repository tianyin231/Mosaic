import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/settings_rows.dart';
import 'package:mosaic/design/components/switch.dart';
import 'package:mosaic/design/components/toast.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/music/ui/controllers/music_providers.dart';
import 'package:mosaic/modules/music/ui/widgets/add_music_folder.dart';

/// 设置页里的「音乐」分区：曲库文件夹、重新扫描、打开时检查新歌、正在播放页的背景（docs/modules/music.md 第 4 节）。
///
/// 打开设置页不会初始化音乐模块；点「添加」「移除」「重新扫描」时才初始化。
class MusicSettingsSection extends ConsumerWidget {
  const MusicSettingsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final s = ref.watch(musicSettingsProvider);
    final ctl = ref.read(musicSettingsProvider.notifier);
    final locale = Localizations.localeOf(context).toLanguageTag();

    final lastScan = s.lastScanMs == null
        ? l10n.music_neverScanned
        : l10n.music_lastScan(
            DateFormat.MMMd(locale).add_Hm().format(
              DateTime.fromMillisecondsSinceEpoch(s.lastScanMs!).toLocal(),
            ),
            s.lastScanCount ?? 0,
          );

    return SettingsGroup(
      title: l10n.music_title,
      children: [
        SettingsRow(
          label: l10n.music_folders,
          description: s.folders.isEmpty
              ? l10n.music_noFolders
              : l10n.music_foldersDescription,
          trailing: AppButton(
            label: l10n.music_addFolder,
            icon: AppIcons.plus,
            onPressed: () => unawaited(addMusicFolder(context, ref)),
          ),
        ),
        for (final folder in s.folders)
          SettingsRow(
            label: folder,
            trailing: AppIconButton(
              icon: AppIcons.trash,
              tooltip: l10n.music_removeFolder,
              onPressed: () async {
                await ctl.removeFolder(folder);
                if (context.mounted) {
                  AppToast.show(context, l10n.music_folderRemoved);
                }
              },
            ),
          ),
        // 名字和按钮不写同一句话（UI-8）
        SettingsRow(
          label: l10n.music_settingsLibrary,
          description: lastScan,
          trailing: AppButton(
            label: l10n.music_rescan,
            icon: AppIcons.arrowClockwise,
            onPressed: s.folders.isEmpty
                ? null
                : () {
                    AppToast.show(context, l10n.music_rescanStarted);
                    unawaited(ctl.rescan());
                  },
          ),
        ),
        SettingsRow(
          label: l10n.music_autoScan,
          description: l10n.music_autoScanDescription,
          trailing: AppSwitch(
            value: s.autoScan,
            semanticLabel: l10n.music_autoScan,
            onChanged: (v) => unawaited(ctl.setAutoScan(v)),
          ),
        ),
        SettingsRow(
          label: l10n.music_coverBackground,
          description: l10n.music_coverBackgroundDescription,
          trailing: AppSwitch(
            value: s.coverBackground,
            semanticLabel: l10n.music_coverBackground,
            onChanged: (v) => unawaited(ctl.setCoverBackground(v)),
          ),
        ),
      ],
    );
  }
}
