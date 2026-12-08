import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/pressable.dart';
import 'package:mosaic/design/components/slider.dart';
import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/controls.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/design/tokens/typography.dart';

/// 设置页的一组：上面一行灰色小标题，下面一张卡片，卡片里一行一个设置，行之间有分割线。
///
/// 设置模块和各模块自己的设置分区都用它，保证样子统一（P1-1 原型的设置页）。
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({super.key, this.title, required this.children});

  final String? title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final mobile = t.formFactor == FormFactor.mobile;
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) rows.add(_Separator(color: t.colors.separator));
      rows.add(children[i]);
    }
    return Semantics(
      container: true,
      label: title,
      explicitChildNodes: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xs,
                0,
                AppSpacing.xs,
                AppSpacing.sm,
              ),
              child: Text(
                title!,
                style: (mobile ? t.text.callout : t.text.caption).copyWith(
                  fontWeight: FontWeight.w600,
                  color: t.colors.textSecondary,
                ),
              ),
            ),
          AppSurface(
            radius: t.radii.lg,
            color: t.colors.card,
            strokeColor: t.colors.cardStroke,
            shadows: t.shadows.card,
            clipContent: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: rows,
            ),
          ),
        ],
      ),
    );
  }
}

class _Separator extends StatelessWidget {
  const _Separator({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(horizontal: SettingsRow.paddingOf(context)),
    child: SizedBox(height: 1, child: ColoredBox(color: color)),
  );
}

/// 设置的一行：左边名字（和可选的说明），右边控件。
///
/// - [stacked] 为 true 时控件放在名字下面、占满整行（手机上放滑块、色块这种宽的控件）
/// - [hint]：强调色的提示文字，比如「要先选窗口材质或背景图，透明度才会生效」
/// - [value]：叠起来时显示在名字右边的值（比如滑块的「30%」）
class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.label,
    this.description,
    this.hint,
    this.value,
    this.trailing,
    this.stacked = false,
    this.onTap,
    this.icon,
  });

  final String label;
  final String? description;
  final String? hint;
  final String? value;
  final Widget? trailing;
  final bool stacked;

  /// 给了的话整行可以点（比如「开源许可 ›」），悬停时变色
  final VoidCallback? onTap;

  /// 名字左边的图标（比如文件「位置」里的文件夹，UI-2）。只在不叠起来时显示
  final IconData? icon;

  /// 行的左右边距。手机屏幕窄，收紧一点（原型手机版是 14）；电脑跟着界面密度
  static double paddingOf(BuildContext context) {
    final t = context.tokens;
    return t.formFactor == FormFactor.mobile
        ? AppSpacing.md
        : t.density.cardPadding;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final mobile = t.formFactor == FormFactor.mobile;
    final pad = paddingOf(context);
    // 名字和控件之间的间距，手机上也收紧（原型手机版是 12）
    final gap = mobile ? AppSpacing.md : AppSpacing.lg;
    final minHeight = mobile
        ? t.density.mobileListRow
        : ControlSizes.settingsRowMinHeight;

    final labelStyle = mobile
        ? t.text.body
        : t.text.callout.copyWith(fontWeight: FontWeight.w500);
    final small = t.text.caption.copyWith(fontWeight: FontWeight.w400);

    final title = Text(label, style: labelStyle);
    final texts = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (stacked && value != null)
          Row(
            children: [
              Expanded(child: title),
              Text(
                value!,
                style: labelStyle.copyWith(
                  color: t.colors.textSecondary,
                  fontFeatures: AppTypography.tabularFigures,
                ),
              ),
            ],
          )
        else
          title,
        if (description != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xxs),
            child: Text(
              description!,
              style: small.copyWith(color: t.colors.textSecondary),
            ),
          ),
        if (hint != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xxs),
            child: Text(
              hint!,
              style: small.copyWith(color: t.colors.accentInk),
            ),
          ),
      ],
    );

    final Widget content;
    if (stacked) {
      content = Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            texts,
            if (trailing != null) ...[
              const SizedBox(height: AppSpacing.md),
              trailing!,
            ],
          ],
        ),
      );
    } else {
      content = Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Row(
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: mobile ? AppIconSizes.mobileNav : AppIconSizes.list,
                color: t.colors.textSecondary,
              ),
              SizedBox(width: mobile ? AppSpacing.md : AppSpacing.sm),
            ],
            Expanded(
              child: trailing == null
                  ? texts
                  : _LabelAndControl(
                      gap: gap,
                      stackGap: AppSpacing.md,
                      stackPadding: AppSpacing.md - AppSpacing.sm,
                      minLabelWidth: ControlSizes.settingsLabelMinWidth,
                      children: [texts, trailing!],
                    ),
            ),
          ],
        ),
      );
    }
    final row = ConstrainedBox(
      constraints: BoxConstraints(minHeight: minHeight),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: pad),
        child: Align(alignment: Alignment.centerLeft, child: content),
      ),
    );
    if (onTap == null) return row;
    return Pressable(
      onPressed: onTap,
      pressScale: null,
      semanticLabel: label,
      builder: (context, states) => AnimatedSurface(
        stateKey: states.key,
        radius: 0,
        color: states.contains(WidgetState.pressed)
            ? t.colors.fillStrong
            : states.contains(WidgetState.hovered)
            ? t.colors.fill
            : const Color(0x00000000),
        child: FocusRing(
          visible: states.contains(WidgetState.focused),
          radius: t.radii.sm,
          child: row,
        ),
      ),
    );
  }
}

/// 带滑块的设置行。电脑上滑块在右边（宽 200，右边显示数值）；手机上滑块在名字下面、占满整行。
///
/// 拖动过程中调用 [onPreview]（只改界面），松手调用 [onCommit]（保存）。
class SettingsSliderRow extends StatelessWidget {
  const SettingsSliderRow({
    super.key,
    required this.label,
    this.description,
    this.hint,
    required this.value,
    required this.min,
    required this.max,
    this.step,
    required this.format,
    required this.onPreview,
    required this.onCommit,
    this.enabled = true,
  });

  final String label;
  final String? description;
  final String? hint;
  final double value;

  /// 为 false 时滑块变灰、不能拖（比如没有背景图时的「背景图模糊」）
  final bool enabled;
  final double min;
  final double max;
  final double? step;

  /// 把值变成显示的文字，比如 `(v) => '${(v * 100).round()}%'`
  final String Function(double value) format;
  final ValueChanged<double> onPreview;
  final ValueChanged<double> onCommit;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final mobile = t.formFactor == FormFactor.mobile;
    final slider = AppSlider(
      value: value.clamp(min, max),
      min: min,
      max: max,
      step: step,
      semanticLabel: label,
      semanticValue: format,
      onChanged: enabled ? onPreview : null,
      onChangeEnd: enabled ? onCommit : null,
    );
    if (mobile) {
      return SettingsRow(
        label: label,
        description: description,
        hint: hint,
        value: format(value),
        stacked: true,
        trailing: slider,
      );
    }
    return SettingsRow(
      label: label,
      description: description,
      hint: hint,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(width: ControlSizes.sliderWidth, child: slider),
          const SizedBox(width: AppSpacing.sm),
          SizedBox(
            width: ControlSizes.sliderValueWidth,
            child: ExcludeSemantics(
              child: Text(
                format(value),
                textAlign: TextAlign.right,
                style: t.text.caption.copyWith(
                  fontWeight: FontWeight.w400,
                  color: t.colors.textSecondary,
                  fontFeatures: AppTypography.tabularFigures,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 名字和右边的控件：放得下就排一行（控件靠右、上下居中），放不下就叠起来
/// （控件在名字下面、靠左，上下多留一点空）。
///
/// 「放得下」= 控件的宽 + 间距 + 名字至少要的宽（名字本身更短就按名字的宽）不超过这一行。
/// 所以右边一个小箭头、一个开关永远不会叠；分段控件、一排色块、滑块在很窄的窗口里才会叠
/// （电脑窗口拖到最窄、手机上放不下的时候）。不按窗口宽度猜，按控件实际多宽算。
class _LabelAndControl extends MultiChildRenderObjectWidget {
  const _LabelAndControl({
    required this.gap,
    required this.stackGap,
    required this.stackPadding,
    required this.minLabelWidth,
    required super.children,
  });

  final double gap;
  final double stackGap;
  final double stackPadding;
  final double minLabelWidth;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderLabelAndControl(
        gap: gap,
        stackGap: stackGap,
        stackPadding: stackPadding,
        minLabelWidth: minLabelWidth,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderLabelAndControl renderObject,
  ) {
    renderObject
      ..gap = gap
      ..stackGap = stackGap
      ..stackPadding = stackPadding
      ..minLabelWidth = minLabelWidth;
  }
}

class _LabelAndControlParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderLabelAndControl extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _LabelAndControlParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _LabelAndControlParentData> {
  _RenderLabelAndControl({
    required this._gap,
    required this._stackGap,
    required this._stackPadding,
    required this._minLabelWidth,
  });

  double _gap;
  set gap(double v) {
    if (v == _gap) return;
    _gap = v;
    markNeedsLayout();
  }

  double _stackGap;
  set stackGap(double v) {
    if (v == _stackGap) return;
    _stackGap = v;
    markNeedsLayout();
  }

  double _stackPadding;
  set stackPadding(double v) {
    if (v == _stackPadding) return;
    _stackPadding = v;
    markNeedsLayout();
  }

  double _minLabelWidth;
  set minLabelWidth(double v) {
    if (v == _minLabelWidth) return;
    _minLabelWidth = v;
    markNeedsLayout();
  }

  RenderBox get _label => firstChild!;
  RenderBox get _control => lastChild!;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _LabelAndControlParentData) {
      child.parentData = _LabelAndControlParentData();
    }
  }

  /// 名字至少要多宽：名字本身比 [_minLabelWidth] 短就按名字的宽
  double get _labelNeeds =>
      math.min(_label.getMaxIntrinsicWidth(double.infinity), _minLabelWidth);

  bool _fits(double width, double controlWidth) =>
      controlWidth + _gap + _labelNeeds <= width;

  @override
  double computeMinIntrinsicWidth(double height) => math.max(
    _label.getMinIntrinsicWidth(height),
    _control.getMinIntrinsicWidth(height),
  );

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _label.getMaxIntrinsicWidth(height) +
      _gap +
      _control.getMaxIntrinsicWidth(height);

  double _heightFor(double width, {required bool max}) {
    double h(RenderBox box, double w) =>
        max ? box.getMaxIntrinsicHeight(w) : box.getMinIntrinsicHeight(w);
    final control = math.min(
      _control.getMaxIntrinsicWidth(double.infinity),
      width,
    );
    if (_fits(width, control)) {
      return math.max(h(_label, width - control - _gap), h(_control, control));
    }
    return _stackPadding * 2 +
        h(_label, width) +
        _stackGap +
        h(_control, width);
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      _heightFor(width, max: false);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _heightFor(width, max: true);

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final width = constraints.hasBoundedWidth
        ? constraints.maxWidth
        : computeMaxIntrinsicWidth(double.infinity);
    return constraints.constrain(Size(width, _heightFor(width, max: true)));
  }

  @override
  void performLayout() {
    final width = constraints.hasBoundedWidth
        ? constraints.maxWidth
        : computeMaxIntrinsicWidth(double.infinity);
    final label = _label.parentData! as _LabelAndControlParentData;
    final control = _control.parentData! as _LabelAndControlParentData;
    // 控件按自己要的宽排（最宽到整行），再看名字还放不放得下
    _control.layout(BoxConstraints(maxWidth: width), parentUsesSize: true);
    final c = _control.size;
    if (_fits(width, c.width)) {
      _label.layout(
        BoxConstraints(maxWidth: width - c.width - _gap),
        parentUsesSize: true,
      );
      final l = _label.size;
      final height = math.max(l.height, c.height);
      label.offset = Offset(0, (height - l.height) / 2);
      control.offset = Offset(width - c.width, (height - c.height) / 2);
      size = constraints.constrain(Size(width, height));
    } else {
      _label.layout(BoxConstraints(maxWidth: width), parentUsesSize: true);
      final l = _label.size;
      label.offset = Offset(0, _stackPadding);
      control.offset = Offset(0, _stackPadding + l.height + _stackGap);
      size = constraints.constrain(
        Size(width, _stackPadding * 2 + l.height + _stackGap + c.height),
      );
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
}
