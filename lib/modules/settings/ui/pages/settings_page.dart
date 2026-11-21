import 'package:flutter/widgets.dart';

import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/modules/settings/ui/sections/about_section.dart';
import 'package:mosaic/modules/settings/ui/sections/appearance_section.dart';
import 'package:mosaic/modules/settings/ui/sections/background_section.dart';
import 'package:mosaic/modules/settings/ui/sections/modules_section.dart';

/// 设置首页：一页滚动到底，内容最宽 720、居中。
///
/// 侧栏布局里工具栏已经显示了「设置」，所以只在手机布局（Dock）下显示大标题（DESIGN.md 第 9 节）。
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final inset = AppLayout.pageInset(t.formFactor);
    final dock =
        AppLayout.navStyleFor(MediaQuery.sizeOf(context).width) ==
        NavStyle.dock;
    final sections = <Widget>[
      if (dock) Text('设置', style: t.text.largeTitle),
      const AppearanceSection(),
      const BackgroundSection(),
      const ModulesSection(),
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
