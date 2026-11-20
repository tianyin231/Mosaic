import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

import 'package:mosaic/design/components/pressable.dart';
import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/controls.dart';
import 'package:mosaic/design/tokens/motion.dart';

/// 开关。可以点，也可以按住滑块左右拖（跟手，松手后按速度用弹簧接上）。
///
/// 尺寸：电脑 40 × 24，手机 50 × 30（来自原型）。打开时是强调色，关闭时是 fillStrong。
class AppSwitch extends StatefulWidget {
  const AppSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.semanticLabel,
    this.focusNode,
  });

  final bool value;

  /// 为 null 时是禁用状态
  final ValueChanged<bool>? onChanged;

  /// 读屏软件读出的名字（开关旁边没有文字时一定要填）
  final String? semanticLabel;

  final FocusNode? focusNode;

  @override
  State<AppSwitch> createState() => _AppSwitchState();
}

class _AppSwitchState extends State<AppSwitch>
    with SingleTickerProviderStateMixin {
  /// 滑块位置：0 = 关，1 = 开
  late final AnimationController _position = AnimationController.unbounded(
    vsync: this,
    value: widget.value ? 1 : 0,
  );
  bool _dragging = false;

  @override
  void didUpdateWidget(AppSwitch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value && !_dragging) {
      _animateTo(widget.value ? 1 : 0);
    }
  }

  @override
  void dispose() {
    _position.dispose();
    super.dispose();
  }

  void _animateTo(double target, {double velocity = 0}) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _position.value = target;
      return;
    }
    _position.animateWith(
      SpringSimulation(AppMotion.snappy, _position.value, target, velocity),
    );
  }

  void _toggle() => widget.onChanged?.call(!widget.value);

  double _travel(ControlSizes sizes) => sizes.switchWidth - sizes.switchHeight;

  void _dragUpdate(DragUpdateDetails d, ControlSizes sizes) {
    _dragging = true;
    _position.value = (_position.value + d.primaryDelta! / _travel(sizes))
        .clamp(0.0, 1.0);
  }

  void _dragEnd(DragEndDetails d, ControlSizes sizes) {
    _dragging = false;
    final velocity = d.primaryVelocity! / _travel(sizes);
    final on = velocity.abs() > 1 ? velocity > 0 : _position.value > 0.5;
    _animateTo(on ? 1 : 0, velocity: velocity);
    if (on != widget.value) widget.onChanged?.call(on);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final sizes = ControlSizes.of(t.formFactor);
    final enabled = widget.onChanged != null;
    const inset = ControlSizes.inset;
    final knob = sizes.switchHeight - inset * 2;

    return Pressable(
      onPressed: enabled ? _toggle : null,
      pressScale: null,
      haptic: PressHaptic.selection,
      isButton: false,
      toggled: widget.value,
      semanticLabel: widget.semanticLabel,
      focusNode: widget.focusNode,
      builder: (context, states) => DisabledFade(
        disabled: !enabled,
        child: FocusRing(
          visible: states.contains(WidgetState.focused),
          radius: sizes.switchHeight / 2,
          child: GestureDetector(
            excludeFromSemantics: true,
            onHorizontalDragUpdate: enabled
                ? (d) => _dragUpdate(d, sizes)
                : null,
            onHorizontalDragEnd: enabled ? (d) => _dragEnd(d, sizes) : null,
            child: AnimatedBuilder(
              animation: _position,
              builder: (context, _) {
                final p = _position.value;
                return SizedBox(
                  width: sizes.switchWidth,
                  height: sizes.switchHeight,
                  child: AppSurface(
                    radius: sizes.switchHeight / 2,
                    color: Color.lerp(
                      t.colors.fillStrong,
                      t.colors.accentFill,
                      p.clamp(0.0, 1.0),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(inset),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        // 用平移而不是改边距：弹簧稍微冲过头时也不会出现负数边距
                        child: Transform.translate(
                          offset: Offset(p * _travel(sizes), 0),
                          child: AppSurface(
                            radius: knob / 2,
                            color: t.colors.knob,
                            shadows: t.shadows.knob,
                            child: SizedBox.square(dimension: knob),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
