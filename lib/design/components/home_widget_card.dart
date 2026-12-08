import 'package:flutter/widgets.dart';

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/controls.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';

/// 首页小组件的卡片：标题 + 右上角可选内容（比如倒计时）+ 内容。
///
/// 卡片样式和设置页的卡片一样（card 底色 + 描边 + 层级 1 阴影，圆角 lg）。
/// 标题：电脑 13 / 600，手机 15 / 600（原型）。电脑上标题行至少和图标按钮一样高（并排时标题对齐）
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
            // 电脑上小组件会并排：标题行都按图标按钮的高度留，有没有右上角的按钮，
            // 并排的标题都在一条线上（UI-4）。手机上一行只有一个，照内容的高度
            ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: mobile
                    ? 0
                    : ControlSizes.of(t.formFactor).iconButton,
              ),
              child: Row(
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
            ),
            SizedBox(height: mobile ? AppSpacing.md : AppSpacing.sm),
            child,
          ],
        ),
      ),
    );
  }
}

/// 首页小组件里还没有内容时（UI-4）：带底色的图标 + 一句标题 + 一句说明 + 可选的按钮。
///
/// 格子宽时排成一行（按钮在右边）；窄时（手机、窄的格子）按钮挪到下一行、靠左
class HomeWidgetEmpty extends StatelessWidget {
  const HomeWidgetEmpty({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? message;

  /// 一般放一个 AppButton
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = t.colors;
    final lead = Row(
      children: [
        AppSurface(
          radius: t.radii.md,
          color: c.accentSoft,
          child: SizedBox.square(
            dimension: ControlSizes.homeEmptyIcon,
            child: Icon(icon, size: AppIconSizes.toolbar, color: c.accentInk),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title, style: t.text.body),
              if (message != null)
                Text(
                  message!,
                  style: t.text.callout.copyWith(color: c.textSecondary),
                ),
            ],
          ),
        ),
      ],
    );
    if (action == null) return lead;
    return LayoutBuilder(
      builder: (context, box) {
        if (box.maxWidth >= ControlSizes.homeWidgetRowWidth) {
          return Row(
            children: [
              Expanded(child: lead),
              const SizedBox(width: AppSpacing.md),
              action!,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            lead,
            const SizedBox(height: AppSpacing.md),
            action!,
          ],
        );
      },
    );
  }
}
