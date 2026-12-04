import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/app_shape.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/controls.dart';
import 'package:mosaic/design/tokens/motion.dart';

/// 按当前状态（悬停、按下、键盘焦点、禁用、选中）构建外观。
typedef PressableBuilder = Widget Function(
  BuildContext context,
  Set<WidgetState> states,
);

/// 按下时的触感反馈（只在手机上生效，DESIGN.md 第 11 节）。
enum PressHaptic {
  none,

  /// 开关、选中：轻触感
  selection,
}

/// 所有可点击组件的底层：统一处理鼠标、触摸、键盘和无障碍。
///
/// - 悬停、按下、键盘焦点、禁用、选中这几种状态通过 [builder] 交给外观去画
/// - 按下时缩小到 0.97，松手用 snappy 弹簧弹回（DESIGN.md 第 8 节）；系统开了「减少动态效果」就不缩放
/// - 键盘：Tab 移动焦点，回车或空格触发
/// - [onPressed] 为 null 时就是禁用状态
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.onPressed,
    required this.builder,
    this.onLongPress,
    this.pressScale = AppMotion.pressedScale,
    this.haptic = PressHaptic.none,
    this.semanticLabel,
    this.isButton = true,
    this.selected,
    this.toggled,
    this.focusNode,
    this.autofocus = false,
  });

  final VoidCallback? onPressed;
  final PressableBuilder builder;
  final VoidCallback? onLongPress;

  /// 按下时缩放到的比例；null 表示不缩放（比如整行的列表项）
  final double? pressScale;

  final PressHaptic haptic;

  /// 读屏软件读出的名字。只有图标、没有文字的按钮一定要填
  final String? semanticLabel;

  /// 读屏软件里是否当作「按钮」
  final bool isButton;

  /// 读屏软件里的「已选中」（比如分段控件的当前项）
  final bool? selected;

  /// 读屏软件里的「开/关」（比如开关）
  final bool? toggled;

  final FocusNode? focusNode;
  final bool autofocus;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable>
    with SingleTickerProviderStateMixin {
  late final AnimationController _scale = AnimationController.unbounded(
    vsync: this,
    value: 1,
  );
  bool _hovered = false;
  bool _pressed = false;
  bool _focusVisible = false;

  /// 组件正在被移除时，手势识别器会补发一个「取消」，这时不能再 setState
  bool _active = true;
  bool _reduceMotion = false;
  bool _mobile = false;

  bool get _enabled => widget.onPressed != null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _mobile = context.tokens.formFactor == FormFactor.mobile;
  }

  @override
  void didUpdateWidget(Pressable oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_enabled && _pressed) _setPressed(false);
  }

  @override
  void activate() {
    super.activate();
    _active = true;
  }

  @override
  void deactivate() {
    _active = false;
    super.deactivate();
  }

  @override
  void dispose() {
    _scale.dispose();
    super.dispose();
  }

  void _update(VoidCallback change) {
    if (_active) {
      setState(change);
    } else {
      change();
    }
  }

  void _setPressed(bool pressed) {
    if (_pressed == pressed) return;
    _update(() => _pressed = pressed);
    final target = widget.pressScale;
    if (target == null || _reduceMotion || !_active) return;
    _scale.animateWith(
      SpringSimulation(
        AppMotion.snappy,
        _scale.value,
        pressed ? target : 1,
        _scale.velocity,
      ),
    );
  }

  void _activate() {
    final onPressed = widget.onPressed;
    if (onPressed == null) return;
    if (widget.haptic == PressHaptic.selection && _mobile) {
      HapticFeedback.selectionClick();
    }
    onPressed();
  }

  void _handleLongPress() {
    final onLongPress = widget.onLongPress;
    if (onLongPress == null || !_enabled) return;
    _setPressed(false);
    if (_mobile) HapticFeedback.mediumImpact();
    onLongPress();
  }

  @override
  Widget build(BuildContext context) {
    final states = <WidgetState>{
      if (!_enabled) WidgetState.disabled,
      if (_enabled && _hovered) WidgetState.hovered,
      if (_enabled && _pressed) WidgetState.pressed,
      if (_enabled && _focusVisible) WidgetState.focused,
      if (widget.selected ?? false) WidgetState.selected,
    };

    Widget child = widget.builder(context, states);
    if (widget.pressScale != null) {
      child = ScaleTransition(scale: _scale, child: child);
    }

    return Semantics(
      container: true,
      button: widget.isButton,
      enabled: _enabled,
      selected: widget.selected,
      toggled: widget.toggled,
      label: widget.semanticLabel,
      onTap: _enabled ? _activate : null,
      // 悬停只看鼠标进出；FocusableActionDetector 自带的悬停回调在触屏模式下不触发
      child: MouseRegion(
        cursor: _enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onEnter: (_) => _update(() => _hovered = true),
        onExit: (_) => _update(() => _hovered = false),
        child: FocusableActionDetector(
          enabled: _enabled,
          focusNode: widget.focusNode,
          autofocus: widget.autofocus,
          onShowFocusHighlight: (v) => _update(() => _focusVisible = v),
          actions: <Type, Action<Intent>>{
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) {
                _activate();
                return null;
              },
            ),
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTapDown: _enabled ? (_) => _setPressed(true) : null,
            onTapUp: _enabled ? (_) => _setPressed(false) : null,
            onTapCancel: _enabled ? () => _setPressed(false) : null,
            onTap: _enabled ? _activate : null,
            onLongPress: widget.onLongPress == null ? null : _handleLongPress,
            child: child,
          ),
        ),
      ),
    );
  }
}

/// 键盘焦点框：用键盘（Tab）移到某个控件上时，在它外面画一圈强调色的框。
///
/// 只在键盘操作时显示，鼠标点击不显示（由 Pressable 的 focused 状态决定）。
/// 输入框是例外：有焦点就显示（AppTextField）。
///
/// **不管显不显示都包同一层**（没焦点时只是不画）：要是有焦点时才多包一层，
/// Flutter 会把里面的东西整个拆掉重建，输入框刚连上的输入法就断了，要点两下才能打字（2026-12-04 修）。
class FocusRing extends StatelessWidget {
  const FocusRing({
    super.key,
    required this.visible,
    required this.radius,
    required this.child,
  });

  final bool visible;

  /// 控件本身的圆角，焦点框的圆角会相应放大
  final double radius;

  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: visible
        ? _RingPainter(color: context.tokens.colors.accent, radius: radius)
        : null,
    child: child,
  );
}

class _RingPainter extends CustomPainter {
  const _RingPainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    const grow = ControlSizes.focusRingGap + ControlSizes.focusRingWidth / 2;
    final rect = (Offset.zero & size).inflate(grow);
    canvas.drawPath(
      AppShape.path(rect, radius + grow),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = ControlSizes.focusRingWidth
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.color != color || old.radius != radius;
}

/// 禁用状态：整体变淡（不透明度见 ControlSizes.disabledOpacity）。
///
/// 这里**故意**只在禁用时包 `Opacity`（和 [FocusRing] 相反）：`Opacity` 在不透明度 1 时也会多一个图层
/// （Flutter 3.50 的 RenderOpacity），每个按钮都一直包着不划算；禁用、启用切换时里面被重建也没关系
/// （输入框的内容在外面的 controller 里，禁用时本来就没有焦点）。
class DisabledFade extends StatelessWidget {
  const DisabledFade({super.key, required this.disabled, required this.child});

  final bool disabled;
  final Widget child;

  @override
  Widget build(BuildContext context) => disabled
      ? Opacity(opacity: ControlSizes.disabledOpacity, child: child)
      : child;
}

/// 把一组状态变成一个可以比较的数字（同样的状态得到同样的数字）。
/// 给 AnimatedSurface 的 stateKey 用。
extension WidgetStatesKey on Set<WidgetState> {
  int get key => fold(0, (k, state) => k | (1 << state.index));
}
