import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/core/app_info.dart';
import 'package:mosaic/core/dev/dev_tools.dart';
import 'package:mosaic/design/components/settings_rows.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/l10n/l10n.dart';

/// 「关于」分组：名字和版本号、开源许可；调试版里还有开发用的页面（组件预览）。
class AboutSection extends ConsumerWidget {
  const AboutSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final caret = Icon(
      AppIcons.caretRight,
      size: AppIconSizes.list,
      color: t.colors.textTertiary,
    );
    return SettingsGroup(
      title: context.l10n.settings_about,
      children: [
        SettingsRow(
          label: AppInfo.name,
          description: context.l10n.settings_appTagline,
          trailing: Text(
            context.l10n.settings_version(AppInfo.version),
            style: t.text.callout.copyWith(color: t.colors.textSecondary),
          ),
        ),
        SettingsRow(
          label: context.l10n.settings_licenses,
          description: context.l10n.settings_licensesDescription,
          onTap: () => context.push('/settings/licenses'),
          trailing: caret,
        ),
        // 开发用的页面（只在调试版里登记，正式版这里是空的）
        for (final tool in ref.watch(devToolsProvider))
          SettingsRow(
            label: context.l10n.settings_devTool(tool.label),
            onTap: () =>
                Navigator.of(context)
                    .push(MaterialPageRoute<void>(builder: tool.builder)),
            trailing: caret,
          ),
      ],
    );
  }
}
