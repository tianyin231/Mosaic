import 'package:flutter/widgets.dart';

import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/spacing.dart';

/// 弹窗（`showAppSheet`）里常用的排版：标题、一段说明、可选的内容、右下角一排按钮。
class AppSheetBody extends StatelessWidget {
  const AppSheetBody({
    super.key,
    required this.title,
    this.message,
    this.child,
    this.scrollable = false,
    required this.actions,
  });

  final String title;
  final String? message;

  /// 说明下面的内容（输入框、列表……）
  final Widget? child;

  /// [child] 可能很长：放不下时它自己滚动，按钮一直看得见
  final bool scrollable;

  /// 按钮，放不下时换行
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: t.text.title),
        if (message != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            message!,
            style: t.text.body.copyWith(color: t.colors.textSecondary),
          ),
        ],
        if (child != null) ...[
          const SizedBox(height: AppSpacing.lg),
          if (scrollable)
            Flexible(child: SingleChildScrollView(child: child))
          else
            child!,
        ],
        const SizedBox(height: AppSpacing.xl),
        Wrap(
          alignment: WrapAlignment.end,
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: actions,
        ),
      ],
    );
  }
}
