import 'package:flutter/physics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/shell/shell_destinations.dart';
import 'package:mosaic/core/module/module_layout.dart';
import 'package:mosaic/design/tokens/motion.dart';

/// 放各个模块页面的容器（StatefulShellRoute 的 navigatorContainerBuilder）。
///
/// - 每个模块的页面切走后保留（滚动位置、输入的内容都还在），只是不显示、不跑动画
/// - 切换模块时，新模块淡入并从 0.98 放大到 1（smooth 弹簧，DESIGN.md 第 8 节）；
///   系统开了「减少动态效果」时只淡入
/// - 被关掉的模块，它的页面直接销毁，不再占内存
class BranchSwitcher extends ConsumerStatefulWidget {
  const BranchSwitcher({
    super.key,
    required this.currentIndex,
    required this.children,
  });

  final int currentIndex;
  final List<Widget> children;

  @override
  ConsumerState<BranchSwitcher> createState() => _BranchSwitcherState();
}

class _BranchSwitcherState extends ConsumerState<BranchSwitcher>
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

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  }

  @override
  void didUpdateWidget(BranchSwitcher oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentIndex != widget.currentIndex) {
      _enter.value = 0;
      _enter.animateWith(SpringSimulation(AppMotion.smooth, 0, 1, 0));
    }
  }

  @override
  void dispose() {
    _enter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final branchIds = ref.watch(shellBranchIdsProvider);
    final layout = ref.watch(moduleLayoutProvider);
    return Stack(
      fit: StackFit.expand,
      children: [
        for (var i = 0; i < widget.children.length; i++)
          _branch(
            widget.children[i],
            active: i == widget.currentIndex,
            alive: i == 0 || layout.isEnabled(branchIds[i]),
          ),
      ],
    );
  }

  Widget _branch(Widget child, {required bool active, required bool alive}) {
    if (!alive) return const SizedBox.shrink();
    // 不管是不是当前分支，外面包的组件类型都一样，这样切换时页面状态不会丢
    return Offstage(
      offstage: !active,
      child: TickerMode(
        enabled: active,
        child: FadeTransition(
          opacity: active ? _opacity : kAlwaysCompleteAnimation,
          child: ScaleTransition(
            scale: active && !_reduceMotion ? _scale : kAlwaysCompleteAnimation,
            child: child,
          ),
        ),
      ),
    );
  }
}

/// 弹簧可能有一点点数值误差超出 0–1，不透明度要限制在范围内。
class _Clamp01 extends Animatable<double> {
  @override
  double transform(double t) => t.clamp(0.0, 1.0);
}
