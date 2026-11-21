import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/design/components/empty_state.dart';
import 'package:mosaic/design/icons/app_icons.dart';

/// 视频模块（占位）：Phase 4 开始做，现在只有一个「即将推出」页面。
///
/// 先放在这里，是为了让外壳（侧栏、Dock）有真实的入口可以检查效果（P1-5 时用户决定的）。
/// id `video` 是正式的，以后不改。
class VideoModule extends AppModule {
  const VideoModule();

  @override
  String get id => 'video';

  @override
  String title(BuildContext context) => '视频';

  @override
  String? description(BuildContext context) => '本地视频、字幕、倍速、手势调节';

  @override
  IconData get icon => AppIcons.filmStrip;

  @override
  IconData get selectedIcon => AppIcons.filmStripFill;

  @override
  List<RouteBase> get routes => [
    GoRoute(
      path: '/video',
      builder: (context, state) => const _ComingSoonPage(),
    ),
  ];
}

class _ComingSoonPage extends StatelessWidget {
  const _ComingSoonPage();

  @override
  Widget build(BuildContext context) {
    // SafeArea：手机布局下避开底部的 Dock
    return const SafeArea(
      child: EmptyState(
        icon: AppIcons.filmStrip,
        title: '视频 · 即将推出',
        message: '本地视频、字幕、倍速、手势调节',
      ),
    );
  }
}
