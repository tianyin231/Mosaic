import 'package:flutter/widgets.dart';

import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/controls.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';

/// 页面顶部的标题（DESIGN.md 第 9 节「页面骨架」）：标题，下面可以有一行说明，右边可以放几个按钮。
///
/// 两级（UI-2）：
/// - 一级页面（模块的第一页和它的几个视图：歌曲、位置、密码、设置、首页）用 [AppPageHeader.large]：
///   大标题、没有返回按钮
/// - 模块里推进来的子页面（专辑、文件夹、新建密码、开源许可）用默认的：返回按钮（能返回时才有）+ 标题
///
/// 外壳的工具栏不写标题，页面的标题只在这里出现一次。
class AppPageHeader extends StatelessWidget {
  const AppPageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
    this.showBack = true,
  }) : large = false;

  /// 一级页面的大标题，没有返回按钮
  const AppPageHeader.large({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
  }) : large = true,
       showBack = false;

  final String title;
  final String? subtitle;

  /// 标题右边的按钮，从左到右排
  final List<Widget> actions;

  /// 为 false 时不放返回按钮（比如两栏右边的详情：它不是推进来的页面，返回会把整个模块关掉）
  final bool showBack;

  /// 一级页面的大标题（[AppPageHeader.large]）
  final bool large;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final navigator = Navigator.of(context);
    final back = showBack && navigator.canPop();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (back) ...[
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
                child: Text(
                  title,
                  style: large ? t.text.largeTitle : t.text.title,
                  // 子页面的标题可能是很长的文件名、条目名：最多两行
                  maxLines: large ? 1 : 2,
                  overflow: TextOverflow.ellipsis,
                ),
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
          Padding(
            // 有返回按钮时和标题的字对齐，不和返回按钮对齐
            padding: EdgeInsets.only(
              left: back
                  ? ControlSizes.of(t.formFactor).iconButton + AppSpacing.sm
                  : 0,
            ),
            child: Text(
              subtitle!,
              style: t.text.callout.copyWith(color: t.colors.textSecondary),
            ),
          ),
        ],
      ],
    );
  }
}
