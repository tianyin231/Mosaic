import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/core/app_info.dart';
import 'package:mosaic/design/components/settings_rows.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';

/// 「关于」分组：名字和版本号、开源许可。
class AboutSection extends StatelessWidget {
  const AboutSection({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return SettingsGroup(
      title: '关于',
      children: [
        SettingsRow(
          label: AppInfo.name,
          description: '模块化工具箱',
          trailing: Text(
            '版本 ${AppInfo.version}',
            style: t.text.callout.copyWith(color: t.colors.textSecondary),
          ),
        ),
        SettingsRow(
          label: '开源许可',
          description: '用到的字体、图标和开源软件包',
          onTap: () => context.push('/settings/licenses'),
          trailing: Icon(
            AppIcons.caretRight,
            size: AppIconSizes.list,
            color: t.colors.textTertiary,
          ),
        ),
      ],
    );
  }
}
