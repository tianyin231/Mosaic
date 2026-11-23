import 'dart:async';

import 'package:flutter/widgets.dart';

import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/controls.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/motion.dart';
import 'package:mosaic/design/tokens/spacing.dart';

/// 轻提示：在屏幕下方短暂显示一句话（比如「已复制」），过一会儿自动消失。
///
/// 同一时间只显示一个，新的会替换旧的。点一下可以提前关闭。读屏软件会自动读出来。
abstract final class AppToast {
  /// 外壳底部被挡住了多高（不含系统安全区），比如 Dock 加上迷你播放条。外壳负责更新。
  /// 轻提示在最外层的浮层里，看不到外壳给页面加的底部留白，所以由外壳告诉它
  static final ValueNotifier<double> shellBottomInset = ValueNotifier(0);

  static _ToastHandle? _current;

  /// 显示一条轻提示。
  static void show(
    BuildContext context,
    String message, {
    IconData? icon,
    Duration duration = AppMotion.toastDuration,
  }) {
    _current?.dismiss(immediately: true);
    // context 可能就是最外层的导航栈本身（命令执行时拿到的就是它），它的浮层在它下面，
    // 往上找不到，这时直接用导航栈自己的浮层
    final overlay =
        Overlay.maybeOf(context, rootOverlay: true) ??
        Navigator.of(context, rootNavigator: true).overlay!;
    final handle = _ToastHandle();
    final entry = OverlayEntry(
      builder: (_) => _ToastView(
        message: message,
        icon: icon,
        duration: duration,
        handle: handle,
        onGone: () {
          handle.remove();
          if (identical(_current, handle)) _current = null;
        },
      ),
    );
    handle.entry = entry;
    _current = handle;
    overlay.insert(entry);
  }

  /// 立即关掉正在显示的轻提示（比如离开页面时）。
  static void dismiss() {
    _current?.dismiss(immediately: true);
    _current = null;
  }
}

class _ToastHandle {
  OverlayEntry? entry;
  _ToastViewState? view;

  void dismiss({bool immediately = false}) {
    if (immediately) {
      remove();
    } else {
      view?.hide();
    }
  }

  void remove() {
    final e = entry;
    entry = null;
    if (e != null && e.mounted) e.remove();
  }
}

class _ToastView extends StatefulWidget {
  const _ToastView({
    required this.message,
    required this.icon,
    required this.duration,
    required this.handle,
    required this.onGone,
  });

  final String message;
  final IconData? icon;
  final Duration duration;
  final _ToastHandle handle;
  final VoidCallback onGone;

  @override
  State<_ToastView> createState() => _ToastViewState();
}

class _ToastViewState extends State<_ToastView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: AppMotion.standard,
  );
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    widget.handle.view = this;
    _anim.forward();
    _timer = Timer(widget.duration, hide);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _anim.dispose();
    if (identical(widget.handle.view, this)) widget.handle.view = null;
    super.dispose();
  }

  void hide() {
    _timer?.cancel();
    if (!mounted) return;
    _anim.reverse().whenComplete(() {
      if (mounted) widget.onGone();
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = t.colors;
    final sizes = ControlSizes.of(t.formFactor);
    final media = MediaQuery.of(context);
    final dock = AppLayout.navStyleFor(media.size.width) == NavStyle.dock;
    // 手机布局下显示在 Dock 上方；有迷你播放条时在它上方
    final bottom =
        media.viewPadding.bottom +
        [
          dock ? AppLayout.dockClearance : AppSpacing.xxl,
          AppToast.shellBottomInset.value,
        ].reduce((a, b) => a > b ? a : b);
    final curved = CurvedAnimation(
      parent: _anim,
      curve: AppMotion.standardCurve,
    );

    return Positioned(
      left: AppSpacing.lg,
      right: AppSpacing.lg,
      bottom: bottom,
      child: Center(
        child: FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween(
              begin: const Offset(0, 0.3),
              end: Offset.zero,
            ).animate(curved),
            child: Semantics(
              liveRegion: true,
              child: GestureDetector(
                onTap: hide,
                child: GlassPanel(
                  kind: GlassKind.popover,
                  radius: sizes.toastHeight / 2,
                  shadows: t.shadows.floating,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: sizes.toastHeight),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                        vertical: AppSpacing.sm,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (widget.icon != null) ...[
                            Icon(
                              widget.icon,
                              size: AppIconSizes.list,
                              color: c.accentInk,
                            ),
                            const SizedBox(width: AppSpacing.sm),
                          ],
                          Flexible(
                            child: Text(
                              widget.message,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: t.text.callout.copyWith(
                                fontWeight: FontWeight.w500,
                                color: c.textPrimary,
                              ),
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
        ),
      ),
    );
  }
}
