import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

import 'package:mosaic/design/tokens/motion.dart';

/// 几页叠在一起，只显示一页，其余的留着（滚动位置、输入的内容都还在），但不画、不跑动画。
///
/// 换页时新的一页淡入并从 0.98 放大到 1（smooth 弹簧，DESIGN.md 第 8 节）；
/// 系统开了「减少动态效果」时只淡入。
class KeepAliveSwitcher extends StatefulWidget {
  const KeepAliveSwitcher({
    super.key,
    required this.current,
    required this.pages,
  });

  /// 显示哪一页（[pages] 的键）
  final Object current;

  /// 每一页。键定位状态：换了先后、多了少了，其他页的状态都不受影响
  final Map<Object, Widget> pages;

  @override
  State<KeepAliveSwitcher> createState() => _KeepAliveSwitcherState();
}

class _KeepAliveSwitcherState extends State<KeepAliveSwitcher>
    with SingleTickerProviderStateMixin {
  late final AnimationController _enter = AnimationController.unbounded(
    vsync: this,
    value: 1,
  );
  late final Animation<double> _opacity = _enter.drive(_Clamp01());
  late final Animation<double> _scale = _enter.drive(
    Tween(begin: AppMotion.moduleEnterScale, end: 1.0),
  );
  bool _reduceMotion = false;

  /// 自己现在是不是显示着。套在另一个切换器里、原来没显示时，入场动画由外面那个放，这里不再放一遍
  bool _visible = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _visible = TickerMode.valuesOf(context).enabled;
  }

  @override
  void didUpdateWidget(KeepAliveSwitcher oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.current == widget.current) return;
    if (_visible) {
      _enter.value = 0;
      _enter.animateWith(SpringSimulation(AppMotion.smooth, 0, 1, 0));
    } else {
      _enter.value = 1;
    }
  }

  @override
  void dispose() {
    _enter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      for (final MapEntry(key: id, value: page) in widget.pages.entries)
        _page(id, page, active: id == widget.current),
    ],
  );

  // 不管显示不显示，外面包的组件类型都一样，这样切换时页面状态不会丢
  Widget _page(Object id, Widget page, {required bool active}) => Offstage(
    key: ValueKey(id),
    offstage: !active,
    child: TickerMode(
      enabled: active,
      child: FadeTransition(
        opacity: active ? _opacity : kAlwaysCompleteAnimation,
        child: ScaleTransition(
          scale: active && !_reduceMotion ? _scale : kAlwaysCompleteAnimation,
          child: page,
        ),
      ),
    ),
  );
}

/// 弹簧可能有一点点数值误差超出 0–1，不透明度要限制在范围内。
class _Clamp01 extends Animatable<double> {
  @override
  double transform(double t) => t.clamp(0.0, 1.0);
}
