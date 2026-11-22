import 'package:flutter/widgets.dart';

import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';

/// 示例模块页面的外框：能滚动、内容居中、最大宽度 [AppLayout.readableMaxWidth]，块之间留 lg 的间距。
///
/// SafeArea：手机布局下避开底部的 Dock。
class DemoPageFrame extends StatelessWidget {
  const DemoPageFrame({super.key, required this.children});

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
                  for (var i = 0; i < children.length; i++) ...[
                    if (i > 0) const SizedBox(height: AppSpacing.lg),
                    children[i],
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
