import 'package:flutter/widgets.dart';

import 'package:mosaic/design/tokens/motion.dart';

/// 页面切换动画（DESIGN.md 第 8 节）：模块里打开新页面时，新页面从右边推进来，
/// 旧页面往左让开一点；用 smooth 弹簧的节奏。系统开了「减少动态效果」时只淡入淡出。
///
/// 页面**没有底色**：内容区底色由外壳在整个内容区画一整块（工具栏和页面连在一起，切换时不动）。
/// 所以旧页面让开时同时淡出，免得两层内容叠在一起。页面本身也不要画底色，
/// 否则半透明的底色叠两层会变深。
class AppPageTransitionsBuilder extends PageTransitionsBuilder {
  const AppPageTransitionsBuilder();

  static final Animatable<Offset> _incoming = Tween(
    begin: const Offset(1, 0),
    end: Offset.zero,
  );
  static final Animatable<Offset> _outgoing = Tween(
    begin: Offset.zero,
    end: const Offset(-0.25, 0),
  );

  @override
  Duration get transitionDuration => AppMotion.page;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    // 被盖住时淡出（新页面推进来时，旧页面在前 60% 里消失）
    final outgoingFade = ReverseAnimation(
      CurvedAnimation(
        parent: secondaryAnimation,
        curve: const Interval(0, AppMotion.pageOutgoingFadeEnd),
      ),
    );
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduceMotion) {
      return FadeTransition(
        opacity: outgoingFade,
        child: FadeTransition(opacity: animation, child: child),
      );
    }

    final curve = AppMotion.pageCurve;
    return FadeTransition(
      opacity: outgoingFade,
      child: SlideTransition(
        position: CurvedAnimation(
          parent: secondaryAnimation,
          curve: curve,
          reverseCurve: curve.flipped,
        ).drive(_outgoing),
        child: SlideTransition(
          position: CurvedAnimation(
            parent: animation,
            curve: curve,
            reverseCurve: curve.flipped,
          ).drive(_incoming),
          child: child,
        ),
      ),
    );
  }
}
