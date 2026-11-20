import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'package:mosaic/core/log/log.dart';
import 'package:mosaic/design/tokens/motion.dart';

/// 切换浅色/深色、强调色时的过渡：先把当前画面拍下来，主题一次切换过去，
/// 再让旧画面在 standard（220ms）里淡出。
///
/// 为什么不用 MaterialApp 自带的主题渐变：它在渐变的每一帧都要用「中间色」重建整个界面，
/// 页面一复杂就会卡。这样做只在切换那一帧重建一次，后面每一帧只是画一张图。
class ThemeCrossfade extends StatefulWidget {
  const ThemeCrossfade({super.key, required this.child});

  final Widget child;

  @override
  State<ThemeCrossfade> createState() => ThemeCrossfadeState();
}

class ThemeCrossfadeState extends State<ThemeCrossfade>
    with SingleTickerProviderStateMixin {
  final GlobalKey _boundary = GlobalKey();
  late final AnimationController _fade = AnimationController(
    vsync: this,
    duration: AppMotion.standard,
  );
  late final Animation<double> _opacity = ReverseAnimation(
    CurvedAnimation(parent: _fade, curve: AppMotion.standardCurve),
  );
  ui.Image? _snapshot;

  /// 在主题变化**之前**调用（这时屏幕上还是旧画面）。
  void captureBeforeChange() {
    final boundary = _boundary.currentContext?.findRenderObject();
    if (boundary is! RenderRepaintBoundary || !boundary.hasSize) return;
    final ui.Image image;
    try {
      image = boundary.toImageSync(
        pixelRatio: MediaQuery.devicePixelRatioOf(context),
      );
    } catch (e, s) {
      // 拍不下来（比如这一帧正在重画）就不做过渡，主题照样会切换
      appLogger('shell').fine('主题过渡的截图失败，这次直接切换', e, s);
      return;
    }
    _snapshot?.dispose();
    setState(() => _snapshot = image);
    _fade.forward(from: 0).whenCompleteOrCancel(_clear);
  }

  void _clear() {
    if (!mounted) return;
    setState(() {
      _snapshot?.dispose();
      _snapshot = null;
    });
  }

  @override
  void dispose() {
    _fade.dispose();
    _snapshot?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = _snapshot;
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(key: _boundary, child: widget.child),
        if (snapshot != null)
          IgnorePointer(
            child: FadeTransition(
              opacity: _opacity,
              child: RawImage(image: snapshot, fit: BoxFit.fill),
            ),
          ),
      ],
    );
  }
}
