import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'package:mosaic/design/components/pressable.dart';
import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/controls.dart';

/// 滑块：在 [min]–[max] 之间选一个数。
///
/// - 点轨道任意位置直接跳过去，按住拖动跟手
/// - 键盘：方向键每次一格（[step]），Home / End 到两头
/// - 拖动过程中不停调用 [onChanged]（用来实时预览），松手时调用一次 [onChangeEnd]（用来保存）
///
/// 尺寸：轨道粗 4；电脑滑块直径 18、整体高 24，手机 26、44（DESIGN.md 14.2）。
/// 已选的部分是 accentFill，没选的是 fillStrong，滑块和开关的一样。
class AppSlider extends StatefulWidget {
  const AppSlider({
    super.key,
    required this.value,
    required this.onChanged,
    this.onChangeEnd,
    this.min = 0,
    this.max = 1,
    this.step,
    this.semanticLabel,
    this.semanticValue,
    this.focusNode,
  }) : assert(max > min);

  final double value;
  final double min;
  final double max;

  /// 每一格的大小。给了的话拖动时会对齐到格子上；不给时键盘每次走全程的 1/20
  final double? step;

  /// 为 null 时是禁用状态
  final ValueChanged<double>? onChanged;
  final ValueChanged<double>? onChangeEnd;

  /// 读屏软件读出的名字
  final String? semanticLabel;

  /// 读屏软件读出的值，比如「30%」。不给时读数字
  final String Function(double value)? semanticValue;

  final FocusNode? focusNode;

  @override
  State<AppSlider> createState() => _AppSliderState();
}

class _AppSliderState extends State<AppSlider> {
  bool _focusVisible = false;

  /// 拖动过程中最后一次算出的值（松手时交给 onChangeEnd）
  double? _last;

  bool get _enabled => widget.onChanged != null;

  double get _keyStep => widget.step ?? (widget.max - widget.min) / 20;

  double _snap(double v) {
    final clamped = v.clamp(widget.min, widget.max);
    final step = widget.step;
    if (step == null) return clamped;
    final snapped = widget.min + ((clamped - widget.min) / step).round() * step;
    // 去掉浮点误差（0.5 + 10 × 0.05 = 1.0000000000000002），保存的值更干净
    final cleaned = (snapped * 1e6).roundToDouble() / 1e6;
    return cleaned.clamp(widget.min, widget.max);
  }

  /// 按横坐标算出值（滑块的圆心可以走到两头）
  double _valueAt(double dx, double width, double knob) {
    final travel = width - knob;
    if (travel <= 0) return widget.min;
    final f = ((dx - knob / 2) / travel).clamp(0.0, 1.0);
    return _snap(widget.min + f * (widget.max - widget.min));
  }

  void _change(double v) {
    _last = v;
    if (v != widget.value) widget.onChanged?.call(v);
  }

  void _end(double v) => widget.onChangeEnd?.call(v);

  /// 键盘、读屏：走一步，马上算「松手」
  void _nudge(double delta) {
    final v = _snap(widget.value + delta);
    _change(v);
    _end(v);
  }

  String _describe(double v) =>
      widget.semanticValue?.call(v) ?? _trim(v.toStringAsFixed(2));

  static String _trim(String s) =>
      s.contains('.') ? s.replaceFirst(RegExp(r'\.?0+$'), '') : s;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final sizes = ControlSizes.of(t.formFactor);
    final knob = sizes.sliderKnob;
    final range = widget.max - widget.min;
    final fraction = ((widget.value - widget.min) / range).clamp(0.0, 1.0);

    return FocusableActionDetector(
      enabled: _enabled,
      focusNode: widget.focusNode,
      mouseCursor: _enabled ? SystemMouseCursors.click : MouseCursor.defer,
      onShowFocusHighlight: (v) => setState(() => _focusVisible = v),
      shortcuts: const {
        SingleActivator(LogicalKeyboardKey.arrowRight): _StepIntent(1),
        SingleActivator(LogicalKeyboardKey.arrowUp): _StepIntent(1),
        SingleActivator(LogicalKeyboardKey.arrowLeft): _StepIntent(-1),
        SingleActivator(LogicalKeyboardKey.arrowDown): _StepIntent(-1),
        SingleActivator(LogicalKeyboardKey.home): _JumpIntent(toMax: false),
        SingleActivator(LogicalKeyboardKey.end): _JumpIntent(toMax: true),
      },
      actions: {
        _StepIntent: CallbackAction<_StepIntent>(
          onInvoke: (i) => _nudge(i.direction * _keyStep),
        ),
        _JumpIntent: CallbackAction<_JumpIntent>(
          onInvoke: (i) =>
              _nudge((i.toMax ? widget.max : widget.min) - widget.value),
        ),
      },
      child: Semantics(
        slider: true,
        enabled: _enabled,
        label: widget.semanticLabel,
        value: _describe(widget.value),
        increasedValue: _describe(_snap(widget.value + _keyStep)),
        decreasedValue: _describe(_snap(widget.value - _keyStep)),
        onIncrease: _enabled ? () => _nudge(_keyStep) : null,
        onDecrease: _enabled ? () => _nudge(-_keyStep) : null,
        child: DisabledFade(
          disabled: !_enabled,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              double at(Offset p) => _valueAt(p.dx, width, knob);
              return GestureDetector(
                excludeFromSemantics: true,
                behavior: HitTestBehavior.opaque,
                onTapDown: _enabled
                    ? (d) => _change(at(d.localPosition))
                    : null,
                onTapUp: _enabled ? (d) => _end(at(d.localPosition)) : null,
                onHorizontalDragStart: _enabled
                    ? (d) => _change(at(d.localPosition))
                    : null,
                onHorizontalDragUpdate: _enabled
                    ? (d) => _change(at(d.localPosition))
                    : null,
                onHorizontalDragEnd: _enabled
                    ? (_) => _end(_last ?? widget.value)
                    : null,
                child: SizedBox(
                  width: width,
                  height: sizes.sliderHeight,
                  child: _SliderVisual(
                    fraction: fraction,
                    knob: knob,
                    focusVisible: _focusVisible,
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _SliderVisual extends StatelessWidget {
  const _SliderVisual({
    required this.fraction,
    required this.knob,
    required this.focusVisible,
  });

  final double fraction;
  final double knob;
  final bool focusVisible;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    const track = ControlSizes.sliderTrack;
    return LayoutBuilder(
      builder: (context, c) {
        final travel = (c.maxWidth - knob).clamp(0.0, double.infinity);
        final center = knob / 2 + travel * fraction;
        final top = (c.maxHeight - track) / 2;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            // 轨道：没选的部分
            Positioned(
              left: knob / 2,
              right: knob / 2,
              top: top,
              height: track,
              child: AppSurface(radius: track / 2, color: t.colors.fillStrong),
            ),
            // 已选的部分
            Positioned(
              left: knob / 2,
              width: center - knob / 2,
              top: top,
              height: track,
              child: AppSurface(radius: track / 2, color: t.colors.accentFill),
            ),
            Positioned(
              left: center - knob / 2,
              top: (c.maxHeight - knob) / 2,
              child: FocusRing(
                visible: focusVisible,
                radius: knob / 2,
                child: AppSurface(
                  radius: knob / 2,
                  color: t.colors.knob,
                  shadows: t.shadows.knob,
                  strokeColor: t.colors.separator,
                  child: SizedBox.square(dimension: knob),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _StepIntent extends Intent {
  const _StepIntent(this.direction);
  final int direction;
}

class _JumpIntent extends Intent {
  const _JumpIntent({required this.toMax});
  final bool toMax;
}
