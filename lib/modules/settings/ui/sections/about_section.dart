import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/core/app_info.dart';
import 'package:mosaic/core/dev/dev_tools.dart';
import 'package:mosaic/design/components/settings_rows.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';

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
          trailing: caret,
        ),
        // 开发用的页面（只在调试版里登记，正式版这里是空的）
        for (final tool in ref.watch(devToolsProvider))
          SettingsRow(
            label: '${tool.label}（开发用）',
            onTap: () =>
                Navigator.of(context)
                    .push(MaterialPageRoute<void>(builder: tool.builder)),
            trailing: caret,
          ),
      ],
    );
  }
}
