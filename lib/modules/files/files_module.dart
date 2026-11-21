import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/design/components/empty_state.dart';
import 'package:mosaic/design/icons/app_icons.dart';

/// 文件模块（占位）：Phase 3 开始做，现在只有一个「即将推出」页面。
///
/// 先放在这里，是为了让外壳（侧栏、Dock）有真实的入口可以检查效果（P1-5 时用户决定的）。
/// id `files` 是正式的，以后不改。
class FilesModule extends AppModule {
  const FilesModule();

  @override
  String get id => 'files';

  @override
  String title(BuildContext context) => '文件';

  @override
  String? description(BuildContext context) => '浏览和预览本地文件：图片、文本、PDF';

  @override
  IconData get icon => AppIcons.folderSimple;

  @override
  IconData get selectedIcon => AppIcons.folderSimpleFill;

  @override
  List<RouteBase> get routes => [
    GoRoute(
      path: '/files',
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
        icon: AppIcons.folderSimple,
        title: '文件 · 即将推出',
        message: '浏览和预览本地文件：图片、文本、PDF',
      ),
    );
  }
}
