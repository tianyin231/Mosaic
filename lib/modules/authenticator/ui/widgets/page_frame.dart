import 'package:flutter/widgets.dart';

import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';

/// 条目、新建、最近删除页面的外框：页面边距、内容最宽 720 居中（DESIGN 第 9 节的阅读类页面）、能滚动。
class VaultPageFrame extends StatelessWidget {
  const VaultPageFrame({
    super.key,
    required this.header,
    required this.children,
  });

  final Widget header;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final inset = AppLayout.pageInset(context.tokens.formFactor);
    // SafeArea：手机布局下避开底部的 Dock
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(inset, inset, inset, AppSpacing.xxl),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppLayout.readableMaxWidth,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                header,
                const SizedBox(height: AppSpacing.xl),
                ...children,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
