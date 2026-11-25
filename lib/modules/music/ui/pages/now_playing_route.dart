import 'dart:async';

import 'package:flutter/widgets.dart';

import 'package:mosaic/core/module/shell_content.dart';
import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/theme/forced_dark_theme.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/motion.dart';
import 'package:mosaic/modules/music/ui/pages/now_playing_page.dart';

/// 打开正在播放页（docs/modules/music.md 第 3 节）。
///
/// - 手机：盖住整个屏幕，从下面滑上来；[coverRect]（播放条上小封面的位置，全局坐标）给了的话，
///   封面从那里「飞」到大图。往下拖跟手收起
/// - 电脑：盖住内容区（侧栏还在），淡入并轻微放大。按 Esc 或「收起」关闭
///
/// [context] 可以是任何地方的（播放条、首页小组件、命令）：电脑上总是推到内容区的导航栈。
Future<void> openNowPlaying(BuildContext context, {Rect? coverRect}) {
  final mobile = context.tokens.formFactor == FormFactor.mobile;
  final navigator = mobile
      ? Navigator.of(context, rootNavigator: true)
      : ShellContent.navigatorOf(context);
  return navigator.push(
    NowPlayingRoute(fullscreen: mobile, coverRect: mobile ? coverRect : null),
  );
}

/// 正在播放页的路由。手机上支持往下拖收起：拖动时直接改路由动画的进度（跟手），
/// 松手后按距离和速度决定收起还是弹回（和 iOS 的返回手势同样的做法）。
class NowPlayingRoute extends PageRoute<void> {
  NowPlayingRoute({required this.fullscreen, this.coverRect});

  final bool fullscreen;

  /// 封面从哪里飞出来（全局坐标）
  final Rect? coverRect;

  /// 正在拖（包括松手后自己走完的那一段）：这时进度是线性的，跟着手指，不再套曲线
  bool _gesture = false;

  static int _openCount = 0;

  /// 正在播放页现在开着（空格播放暂停的快捷键在这里也生效）
  static bool get isOpen => _openCount > 0;

  @override
  void install() {
    super.install();
    _openCount++;
  }

  @override
  void dispose() {
    _openCount--;
    super.dispose();
  }

  static NowPlayingRoute? of(BuildContext context) {
    final route = ModalRoute.of(context);
    return route is NowPlayingRoute ? route : null;
  }

  /// 打开的进度（0 = 收起，1 = 完全展开），已经套好曲线；页面里飞的封面用它
  double get progress {
    final v = animation?.value ?? 1;
    return _gesture ? v : AppMotion.pageCurve.transform(v);
  }

  @override
  bool get opaque => true;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration => AppMotion.page;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => const ForcedDarkTheme(child: NowPlayingPage());

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final curved = _gesture
        ? animation
        : CurvedAnimation(parent: animation, curve: AppMotion.pageCurve);
    if (reduce) return FadeTransition(opacity: curved, child: child);
    if (fullscreen) {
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
          begin: AppMotion.moduleEnterScale,
          end: 1.0,
        ).animate(curved),
        child: child,
      ),
    );
  }

  // ───────────── 手机：往下拖收起 ─────────────

  void dragStart() {
    if (!fullscreen || _gesture || !isCurrent) return;
    navigator!.didStartUserGesture();
    setState(() => _gesture = true);
  }

  /// [fraction]：这次往下拖了页面高度的多少
  void dragUpdate(double fraction) {
    if (!_gesture) return;
    final c = controller!;
    c.value = (c.value - fraction).clamp(0.0, 1.0);
  }

  /// [velocity]：松手时往下的速度（逻辑像素/秒）
  void dragEnd(double velocity) {
    if (!_gesture) return;
    final c = controller!;
    final dismiss =
        velocity > NowPlayingSizes.dismissVelocity ||
        (velocity > -NowPlayingSizes.dismissVelocity &&
            c.value < 1 - NowPlayingSizes.dismissFraction);
    if (dismiss) {
      navigator!.pop();
      if (c.isAnimating) {
        unawaited(
          c.animateBack(
            0,
            duration: AppMotion.page * c.value,
            curve: Curves.easeOut,
          ),
        );
      }
    } else {
      unawaited(
        c.animateTo(
          1,
          duration: AppMotion.page * (1 - c.value),
          curve: Curves.easeOut,
        ),
      );
    }
    if (!c.isAnimating) {
      _endGesture();
      return;
    }
    late final AnimationStatusListener done;
    done = (status) {
      if (status.isAnimating) return;
      c.removeStatusListener(done);
      _endGesture();
    };
    c.addStatusListener(done);
  }

  void _endGesture() {
    if (!_gesture) return;
    navigator?.didStopUserGesture();
    _gesture = false;
    if (isActive) setState(() {});
  }
}
