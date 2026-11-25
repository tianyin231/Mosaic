import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/design/components/empty_state.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/files/spike/files_spike_page.dart';

/// 文件模块（占位）：Phase 3 开始做，现在只有一个「即将推出」页面。
///
/// 先放在这里，是为了让外壳（侧栏、Dock）有真实的入口可以检查效果（P1-5 时用户决定的）。
/// id `files` 是正式的，以后不改。
class FilesModule extends AppModule {
  const FilesModule();

  @override
  String get id => 'files';

  @override
  String title(BuildContext context) => context.l10n.files_title;

  @override
  String? description(BuildContext context) => context.l10n.files_description;

  @override
  IconData get icon => AppIcons.folderSimple;

  @override
  IconData get selectedIcon => AppIcons.folderSimpleFill;

  @override
  List<RouteBase> get routes => [
    GoRoute(
      path: '/files',
      // P3-1 验证页（只在分支 spike/p3-1 上）
      builder: (context, state) => const FilesSpikePage(),
    ),
  ];
}

// 验证分支上暂时不用（main 上还在用）
// ignore: unused_element
class _ComingSoonPage extends StatelessWidget {
  const _ComingSoonPage();

  @override
  Widget build(BuildContext context) {
    // SafeArea：手机布局下避开底部的 Dock
    final l10n = context.l10n;
    return SafeArea(
      child: EmptyState(
        icon: AppIcons.folderSimple,
        title: l10n.common_comingSoon(l10n.files_title),
        message: l10n.files_description,
      ),
    );
  }
}
