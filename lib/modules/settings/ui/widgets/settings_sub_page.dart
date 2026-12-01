import 'package:flutter/widgets.dart';

import 'package:mosaic/design/components/page_header.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';

/// 设置里的子页面（插件管理、插件详情）：返回按钮 + 标题，下面是几个分组，内容最宽 720、居中。
class SettingsSubPage extends StatelessWidget {
  const SettingsSubPage({
    super.key,
    required this.title,
    this.subtitle,
    required this.children,
  });

  final String title;
  final String? subtitle;

  /// 一个个分组，中间自动留间距
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final inset = AppLayout.pageInset(context.tokens.formFactor);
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
                  AppPageHeader(title: title, subtitle: subtitle),
                  for (final child in children) ...[
                    const SizedBox(height: AppSpacing.xl),
                    child,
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
