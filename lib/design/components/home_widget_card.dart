import 'package:flutter/widgets.dart';

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/spacing.dart';

/// 首页小组件的卡片：标题 + 右上角可选内容（比如倒计时）+ 内容。
///
/// 卡片样式和设置页的卡片一样（card 底色 + 描边 + 层级 1 阴影，圆角 lg）。
/// 标题：电脑 13 / 600，手机 15 / 600（原型）。
class HomeWidgetCard extends StatelessWidget {
  const HomeWidgetCard({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
  });

  final String title;
  final Widget? trailing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final mobile = t.formFactor == FormFactor.mobile;
    return Semantics(
      container: true,
      label: title,
      explicitChildNodes: true,
      child: AppSurface(
        radius: t.radii.lg,
        color: t.colors.card,
        strokeColor: t.colors.cardStroke,
        shadows: t.shadows.card,
        padding: EdgeInsets.all(t.density.cardPadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: (mobile ? t.text.body : t.text.callout).copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            child,
          ],
        ),
      ),
    );
  }
}
