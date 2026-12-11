import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

import 'package:mosaic/design/components/pressable.dart';
import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/controls.dart';
import 'package:mosaic/design/tokens/motion.dart';
import 'package:mosaic/design/tokens/spacing.dart';

/// 分段控件里的一段。
@immutable
class AppSegment<T> {
  const AppSegment({required this.value, required this.label});

  final T value;
  final String label;
}

/// 分段控件：几个选项里选一个（比如「浅色 / 深色 / 跟随系统」）。
///
/// 浅灰底槽里有一个白色（深色模式下是灰色）的选中块，切换时用 snappy 弹簧滑过去。
/// 每一段一样宽，宽度取最长的那段；[expand] 为 true 时撑满父组件。
class SegmentedControl<T> extends StatefulWidget {
  const SegmentedControl({
    super.key,
    required this.segments,
    required this.selected,
    required this.onChanged,
    this.expand = false,
  }) : assert(segments.length > 0);

  final List<AppSegment<T>> segments;
  final T selected;

  /// 为 null 时是禁用状态
  final ValueChanged<T>? onChanged;

  final bool expand;

  @override
  State<SegmentedControl<T>> createState() => _SegmentedControlState<T>();
}

class _SegmentedControlState<T> extends State<SegmentedControl<T>>
    with SingleTickerProviderStateMixin {
  /// 选中块的位置，单位是「第几段」，可以是小数（滑动途中）
  late final AnimationController _thumb = AnimationController.unbounded(
    vsync: this,
    value: _selectedIndex.toDouble(),
  );

  int get _selectedIndex {
    final i = widget.segments.indexWhere((s) => s.value == widget.selected);
    return i < 0 ? 0 : i;
  }

  @override
  void didUpdateWidget(SegmentedControl<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    final target = _selectedIndex.toDouble();
    if (_thumb.value == target) return;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _thumb.value = target;
    } else {
      _thumb.animateWith(
        SpringSimulation(
          AppMotion.snappy,
          _thumb.value,
          target,
          _thumb.velocity,
        ),
      );
    }
  }

  @override
  void dispose() {
    _thumb.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final sizes = ControlSizes.of(t.formFactor);
    final n = widget.segments.length;
    const inset = ControlSizes.inset;

    final control = SizedBox(
      height: sizes.segmentedHeight,
      child: AppSurface(
        radius: t.radii.sm,
        color: t.colors.fill,
        padding: const EdgeInsets.all(inset),
        child: Stack(
          children: [
            Positioned.fill(
              child: AnimatedBuilder(
                animation: _thumb,
                builder: (context, child) => FractionallySizedBox(
                  widthFactor: 1 / n,
                  alignment: Alignment(
                    n == 1 ? 0 : -1 + 2 * _thumb.value / (n - 1),
                    0,
                  ),
                  child: child,
                ),
                child: AppSurface(
                  radius: t.radii.segmentThumb,
                  color: t.colors.thumb,
                  shadows: t.shadows.thumb,
                ),
              ),
            ),
            Row(
              children: [
                for (final segment in widget.segments)
                  Expanded(child: _segment(context, segment)),
              ],
            ),
          ],
        ),
      ),
    );
    return DisabledFade(
      disabled: widget.onChanged == null,
      // IntrinsicWidth + Expanded：每段一样宽，宽度取最长的那段
      child: widget.expand ? control : IntrinsicWidth(child: control),
    );
  }

  Widget _segment(BuildContext context, AppSegment<T> segment) {
    final t = context.tokens;
    final selected = segment.value == widget.selected;
    final onChanged = widget.onChanged;
    return Pressable(
      onPressed: onChanged == null
          ? null
          : () {
              if (!selected) onChanged(segment.value);
            },
      haptic: PressHaptic.selection,
      selected: selected,
      builder: (context, states) {
        final strong = selected || states.contains(WidgetState.hovered);
        return FocusRing(
          visible: states.contains(WidgetState.focused),
          radius: t.radii.segmentThumb,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: ControlSizes.segmentMinWidth,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: Center(
                // 放不下时（电脑窗口拖到最窄）字整体缩小一点，不截成「文…」（UI-5）。
                // FittedBox 量宽度时照字原来的宽度，「每段一样宽、取最长的」不受影响
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    segment.label,
                    maxLines: 1,
                    style: t.text.callout.copyWith(
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: strong
                          ? t.colors.textPrimary
                          : t.colors.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
