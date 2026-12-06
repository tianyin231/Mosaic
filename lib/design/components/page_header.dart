import 'package:flutter/widgets.dart';

import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';

/// 子页面顶部：返回按钮（能返回时才有）+ 标题，下面可以有一行说明。
///
/// 外壳的工具栏只显示模块名，模块里打开的子页面（比如开源许可）用它放返回按钮。
/// 右边可以放几个按钮（[actions]，比如「编辑」）。
class AppPageHeader extends StatelessWidget {
  const AppPageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
    this.showBack = true,
  });

  final String title;
  final String? subtitle;

  /// 标题右边的按钮，从左到右排
  final List<Widget> actions;

  /// 为 false 时不放返回按钮（比如两栏右边的详情：它不是推进来的页面，返回会把整个模块关掉）
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final navigator = Navigator.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (showBack && navigator.canPop()) ...[
              AppIconButton(
                icon: AppIcons.caretLeft,
                tooltip: context.l10n.common_back,
                onPressed: () => navigator.maybePop(),
              ),
              const SizedBox(width: AppSpacing.sm),
            ],
            Expanded(
              child: Semantics(
                header: true,
                child: Text(title, style: t.text.title),
              ),
            ),
            for (final a in actions) ...[
              const SizedBox(width: AppSpacing.sm),
              a,
            ],
          ],
        ),
        if (subtitle != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            subtitle!,
            style: t.text.callout.copyWith(color: t.colors.textSecondary),
          ),
        ],
      ],
    );
  }
}
