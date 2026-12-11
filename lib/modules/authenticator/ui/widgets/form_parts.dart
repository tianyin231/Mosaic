import 'package:flutter/widgets.dart';

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/settings_rows.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/spacing.dart';

/// 表单卡片里的一行：上面一行灰色的小字（这一项叫什么），下面是输入框。
/// 和设置页的卡片一样的左右边距。
class FormRow extends StatelessWidget {
  const FormRow({super.key, this.label, required this.child, this.below});

  final String? label;
  final Widget child;

  /// 输入框下面的一行（错误、提示）
  final Widget? below;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final pad = SettingsRow.paddingOf(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(pad, AppSpacing.md, pad, AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (label != null) ...[
            FieldLabel(label!),
            const SizedBox(height: AppSpacing.xs),
          ],
          child,
          if (below != null) ...[
            SizedBox(
              height: t.formFactor == FormFactor.mobile
                  ? AppSpacing.sm
                  : AppSpacing.xs,
            ),
            below!,
          ],
        ],
      ),
    );
  }
}

/// 一项的名字（灰色小字）。详情和表单都用
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final mobile = t.formFactor == FormFactor.mobile;
    return Text(
      text,
      style: (mobile ? t.text.callout : t.text.caption).copyWith(
        color: t.colors.textSecondary,
      ),
    );
  }
}

/// 输入框下面的一行小字：错误是红的，提示是强调色
class FormMessage extends StatelessWidget {
  const FormMessage(this.text, {super.key, this.error = false});

  final String text;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      liveRegion: true,
      child: Text(
        text,
        style: t.text.caption.copyWith(
          fontWeight: FontWeight.w400,
          color: error ? t.colors.dangerInk : t.colors.accentInk,
        ),
      ),
    );
  }
}

/// 一排按钮（「添加网址」、验证码的「扫码」「从图片认」……）
class FormActions extends StatelessWidget {
  const FormActions({super.key, required this.children, this.attached = true});

  final List<Widget> children;

  /// 跟在一张卡片下面（和卡片隔一小段）；为 false 时上面没有卡片（还没加验证码、字段），
  /// 不留这一小段，和别的几块隔得一样远（UI-7）
  final bool attached;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: attached ? AppSpacing.sm : 0),
    child: Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: children,
    ),
  );
}

/// 「添加网址」「添加验证码」「添加字段」：三个长一样（加号 + 强调色的字，UI-7）
class FormAddButton extends StatelessWidget {
  const FormAddButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => AppButton(
    label: label,
    icon: AppIcons.plus,
    variant: AppButtonVariant.plain,
    onPressed: onPressed,
  );
}
