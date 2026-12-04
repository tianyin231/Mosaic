import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart'
    show InputDecoration, Material, MaterialType, TextField;
import 'package:flutter/widgets.dart';

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/pressable.dart';
import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/controls.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';

/// 输入框：浅灰底、圆角，聚焦时外面有一圈强调色的框。
///
/// 可以在左边放一个图标（比如搜索的放大镜），[clearable] 为 true 时有内容就显示清空按钮，
/// 右边还能放别的小按钮（[trailing]，比如密码的「显示」）。
/// [maxLines] 不是 1 时是多行的（备注）：至少一行高，随内容变高，到 [maxLines] 行后在框里滚动。
/// [sensitive] 用在密码、密钥这类内容上：输入法不联想、不记住输入的词。
/// 底层用的是 Flutter 的 TextField，所以复制粘贴、输入法、选择文字这些都是系统原生的行为。
class AppTextField extends StatefulWidget {
  const AppTextField({
    super.key,
    this.controller,
    this.focusNode,
    this.placeholder,
    this.icon,
    this.onChanged,
    this.onSubmitted,
    this.enabled = true,
    this.autofocus = false,
    this.obscureText = false,
    this.clearable = false,
    this.keyboardType,
    this.textInputAction,
    this.maxLines = 1,
    this.sensitive = false,
    this.trailing,
  });

  final TextEditingController? controller;
  final FocusNode? focusNode;

  /// 没有内容时显示的灰色提示文字
  final String? placeholder;

  /// 左边的图标
  final IconData? icon;

  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool enabled;
  final bool autofocus;

  /// 密码这类内容用圆点显示
  final bool obscureText;

  /// 有内容时在右边显示清空按钮
  final bool clearable;

  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;

  /// 最多显示几行；null 表示不限（一直变高）。不是 1 时是多行输入框，回车换行
  final int? maxLines;

  /// 密码、密钥：关掉输入法的联想和学习（[obscureText] 为 true 时系统本来就会关，显示出来时也要关）
  final bool sensitive;

  /// 右边的小按钮（在清空按钮前面）
  final Widget? trailing;

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  TextEditingController? _ownController;
  FocusNode? _ownFocusNode;

  TextEditingController get _controller =>
      widget.controller ?? (_ownController ??= TextEditingController());
  FocusNode get _focusNode =>
      widget.focusNode ?? (_ownFocusNode ??= FocusNode());

  @override
  void initState() {
    super.initState();
    _controller.addListener(_rebuild);
    _focusNode.addListener(_rebuild);
  }

  @override
  void didUpdateWidget(AppTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      (oldWidget.controller ?? _ownController)?.removeListener(_rebuild);
      _controller.addListener(_rebuild);
    }
    if (oldWidget.focusNode != widget.focusNode) {
      (oldWidget.focusNode ?? _ownFocusNode)?.removeListener(_rebuild);
      _focusNode.addListener(_rebuild);
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_rebuild);
    _focusNode.removeListener(_rebuild);
    _ownController?.dispose();
    _ownFocusNode?.dispose();
    super.dispose();
  }

  void _rebuild() => setState(() {});

  void _clear() {
    _controller.clear();
    widget.onChanged?.call('');
    _focusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = t.colors;
    final mobile = t.formFactor == FormFactor.mobile;
    final sizes = ControlSizes.of(t.formFactor);
    final iconSize = mobile ? AppIconSizes.toolbar : AppIconSizes.list;
    final showClear =
        widget.clearable && widget.enabled && _controller.text.isNotEmpty;
    final multiline = widget.maxLines != 1;

    return DisabledFade(
      disabled: !widget.enabled,
      child: FocusRing(
        visible: _focusNode.hasFocus,
        radius: t.radii.sm,
        child: AppSurface(
          radius: t.radii.sm,
          color: c.fill,
          child: ConstrainedBox(
            constraints: multiline
                ? BoxConstraints(minHeight: sizes.fieldHeight)
                : BoxConstraints.tightFor(height: sizes.fieldHeight),
            child: Row(
              children: [
                SizedBox(
                  width: widget.icon == null ? AppSpacing.md : AppSpacing.sm,
                ),
                if (widget.icon != null) ...[
                  Icon(widget.icon, size: iconSize, color: c.textSecondary),
                  const SizedBox(width: AppSpacing.sm),
                ],
                Expanded(
                  child: multiline
                      ? Padding(
                          // 多行时上下留白，第一行和单行时的位置一样
                          padding: EdgeInsets.symmetric(
                            vertical: (sizes.fieldHeight - _lineHeight(t)) / 2,
                          ),
                          child: _field(t),
                        )
                      : _field(t),
                ),
                ?widget.trailing,
                if (showClear)
                  Pressable(
                    onPressed: _clear,
                    semanticLabel: context.l10n.design_clear,
                    builder: (context, states) => Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                      ),
                      child: Icon(
                        AppIcons.xCircleFill,
                        size: iconSize,
                        color: states.contains(WidgetState.hovered)
                            ? c.textSecondary
                            : c.textTertiary,
                      ),
                    ),
                  )
                else
                  const SizedBox(width: AppSpacing.md),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _field(AppTokens t) {
    final c = t.colors;
    // TextField 需要外面有一个 Material；用透明的，不画任何 Material 样式
    return Material(
      type: MaterialType.transparency,
      child: TextField(
        controller: _controller,
        focusNode: _focusNode,
        enabled: widget.enabled,
        autofocus: widget.autofocus,
        obscureText: widget.obscureText,
        maxLines: widget.obscureText ? 1 : widget.maxLines,
        minLines: 1,
        autocorrect: !widget.sensitive,
        enableSuggestions: !widget.sensitive,
        enableIMEPersonalizedLearning: !widget.sensitive,
        keyboardType:
            widget.keyboardType ??
            (widget.maxLines != 1 ? TextInputType.multiline : null),
        textInputAction: widget.textInputAction,
        onChanged: widget.onChanged,
        onSubmitted: widget.onSubmitted,
        style: t.text.body.copyWith(color: c.textPrimary),
        cursorColor: c.accent,
        decoration: InputDecoration.collapsed(
          hintText: widget.placeholder,
          hintStyle: t.text.body.copyWith(color: c.textTertiary),
        ),
      ),
    );
  }

  static double _lineHeight(AppTokens t) =>
      (t.text.body.fontSize ?? 0) * (t.text.body.height ?? 1);
}
