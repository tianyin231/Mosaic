import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/controls.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/motion.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';

/// 弹出一个 Sheet，关闭时返回 [Navigator.pop] 传回的值。
///
/// 按窗口宽度决定样子（DESIGN.md 第 9、11 节）：
/// - 窄（< 600，手机布局）：从底部滑上来的悬浮卡片，可以往下拖关闭，跟手，松手按速度判断
/// - 宽：屏幕中间的弹窗，淡入并轻微放大
///
/// 都是浮层毛玻璃 + 层级 3 阴影；点后面的遮罩、按 Esc 或系统返回都能关闭（[dismissible] 为 true 时）。
Future<T?> showAppSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool dismissible = true,
  String? barrierLabel,
}) {
  // 推到最外层的导航栈上：模块页面在外壳的分支导航栈里，推在那里会被 Dock 挡住，
  // 遮罩也盖不住侧栏
  final navigator = Navigator.of(context, rootNavigator: true);
  final bottom =
      AppLayout.navStyleFor(MediaQuery.sizeOf(context).width) == NavStyle.dock;
  return navigator.push(
    _AppSheetRoute<T>(
      builder: builder,
      bottom: bottom,
      dismissible: dismissible,
      label: barrierLabel ?? context.l10n.common_close,
      barrierTint: context.tokens.colors.scrim,
      themes: InheritedTheme.capture(from: context, to: navigator.context),
    ),
  );
}

class _AppSheetRoute<T> extends PopupRoute<T> {
  _AppSheetRoute({
    required this.builder,
    required this.bottom,
    required this.dismissible,
    required this.label,
    required this.barrierTint,
    required this.themes,
  });

  final WidgetBuilder builder;
  final bool bottom;
  final bool dismissible;
  final String label;
  final Color barrierTint;
  final CapturedThemes themes;

  @override
  Color? get barrierColor => barrierTint;

  @override
  bool get barrierDismissible => dismissible;

  @override
  String? get barrierLabel => label;

  @override
  Duration get transitionDuration =>
      bottom ? AppMotion.sheet : AppMotion.popover;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    // 把调用处的主题带过来（比如调用处外面包了别的 Theme）
    final content = Builder(builder: builder);
    return themes.wrap(
      bottom
          ? _BottomSheetFrame(dismissible: dismissible, child: content)
          : _DialogFrame(child: content),
    );
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: AppMotion.popoverCurve,
      reverseCurve: AppMotion.popoverCurve.flipped,
    );
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduceMotion) return FadeTransition(opacity: curved, child: child);
    if (bottom) {
      return SlideTransition(
        position: Tween(
          begin: const Offset(0, 1),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      );
    }
    return FadeTransition(
      opacity: curved,
      child: ScaleTransition(
        scale: Tween(
          begin: AppMotion.popoverEnterScale,
          end: 1.0,
        ).animate(curved),
        child: child,
      ),
    );
  }
}

/// 宽屏：屏幕中间的弹窗。
class _DialogFrame extends StatelessWidget {
  const _DialogFrame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppLayout.dialogMaxWidth,
            ),
            child: GlassPanel(
              kind: GlassKind.popover,
              radius: t.radii.xl,
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// 手机布局：底部的悬浮卡片，可以往下拖关闭。
class _BottomSheetFrame extends StatefulWidget {
  const _BottomSheetFrame({required this.dismissible, required this.child});

  final bool dismissible;
  final Widget child;

  @override
  State<_BottomSheetFrame> createState() => _BottomSheetFrameState();
}

class _BottomSheetFrameState extends State<_BottomSheetFrame>
    with SingleTickerProviderStateMixin {
  /// 往下甩的速度超过这个值（逻辑像素/秒）就关闭
  static const double _flingVelocity = 700;

  /// 往下拖了多少像素
  late final AnimationController _drag = AnimationController.unbounded(
    vsync: this,
  );
  final GlobalKey _sheetKey = GlobalKey();
  bool _closing = false;

  @override
  void dispose() {
    _drag.dispose();
    super.dispose();
  }

  void _onDragUpdate(DragUpdateDetails d) {
    if (!widget.dismissible || _closing) return;
    // 往上拖有阻力（只走 1/5），往下拖跟手
    final delta = d.primaryDelta!;
    final next =
        _drag.value + (_drag.value <= 0 && delta < 0 ? delta / 5 : delta);
    _drag.value = math.max(next, -AppSpacing.lg);
  }

  void _onDragEnd(DragEndDetails d) {
    if (!widget.dismissible || _closing) return;
    final height = _sheetKey.currentContext?.size?.height ?? 1;
    final velocity = d.primaryVelocity ?? 0;
    // 往下甩得够快，或者拖过了 1/3，就关闭；否则弹回去
    if (velocity > _flingVelocity || _drag.value > height / 3) {
      _closing = true;
      Navigator.of(context).maybePop();
      return;
    }
    _drag.animateWith(
      SpringSimulation(AppMotion.smooth, _drag.value, 0, velocity),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final media = MediaQuery.of(context);
    final maxHeight =
        (media.size.height - media.viewInsets.bottom) *
        AppLayout.sheetMaxHeightFactor;
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: Align(
        alignment: Alignment.bottomCenter,
        child: AnimatedBuilder(
          animation: _drag,
          builder: (context, child) =>
              Transform.translate(offset: Offset(0, _drag.value), child: child),
          child: GestureDetector(
            onVerticalDragUpdate: _onDragUpdate,
            onVerticalDragEnd: _onDragEnd,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.sm,
                0,
                AppSpacing.sm,
                math.max(media.viewPadding.bottom, AppSpacing.sm),
              ),
              child: ConstrainedBox(
                key: _sheetKey,
                constraints: BoxConstraints(maxHeight: maxHeight),
                child: GlassPanel(
                  kind: GlassKind.popover,
                  radius: t.radii.xl,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: AppSpacing.sm,
                          ),
                          child: AppSurface(
                            radius: ControlSizes.sheetHandleHeight / 2,
                            color: t.colors.fillStrong,
                            child: const SizedBox(
                              width: ControlSizes.sheetHandleWidth,
                              height: ControlSizes.sheetHandleHeight,
                            ),
                          ),
                        ),
                      ),
                      Flexible(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.lg,
                            0,
                            AppSpacing.lg,
                            AppSpacing.lg,
                          ),
                          child: widget.child,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
