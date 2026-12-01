import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/module/module_providers.dart';

import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/settings/ui/sections/about_section.dart';
import 'package:mosaic/modules/settings/ui/sections/appearance_section.dart';
import 'package:mosaic/modules/settings/ui/sections/background_section.dart';
import 'package:mosaic/modules/settings/ui/sections/plugins_section.dart';

/// 设置首页：一页滚动到底，内容最宽 720、居中。
/// 顺序：外观 → 背景与透明 → 插件 → 各模块自己的分区 → 关于。
///
/// 侧栏布局里工具栏已经显示了「设置」，所以只在手机布局（Dock）下显示大标题（DESIGN.md 第 9 节）。
class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  static const String _ownId = 'settings';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final inset = AppLayout.pageInset(t.formFactor);
    final dock =
        AppLayout.navStyleFor(MediaQuery.sizeOf(context).width) ==
        NavStyle.dock;
    final sections = <Widget>[
      if (dock) Text(context.l10n.settings_title, style: t.text.largeTitle),
      const AppearanceSection(),
      const BackgroundSection(),
      const PluginsSection(),
      // 各模块自己的设置（打开着的、按用户排的顺序）
      for (final m in ref.watch(enabledModulesProvider))
        if (m.id != _ownId) ?m.buildSettingsSection(context),
      const AboutSection(),
    ];
    return SafeArea(
      child: ListView(
        padding: EdgeInsets.fromLTRB(inset, inset, inset, AppSpacing.xxl),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppLayout.readableMaxWidth,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < sections.length; i++) ...[
                    if (i > 0) const SizedBox(height: AppSpacing.xl),
                    sections[i],
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
