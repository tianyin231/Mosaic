import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/design/components/empty_state.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/l10n/l10n.dart';

/// 音乐模块（占位）：Phase 2 开始做，现在只有一个「即将推出」页面。
///
/// 先放在这里，是为了让外壳（侧栏、Dock）有真实的入口可以检查效果（P1-5 时用户决定的）。
/// id `music` 是正式的，以后不改。
class MusicModule extends AppModule {
  const MusicModule();

  @override
  String get id => 'music';

  @override
  String title(BuildContext context) => context.l10n.music_title;

  @override
  String? description(BuildContext context) => context.l10n.music_description;

  @override
  IconData get icon => AppIcons.musicNotes;

  @override
  IconData get selectedIcon => AppIcons.musicNotesFill;

  @override
  List<RouteBase> get routes => [
    GoRoute(
      path: '/music',
      builder: (context, state) => const _ComingSoonPage(),
    ),
  ];
}

class _ComingSoonPage extends StatelessWidget {
  const _ComingSoonPage();

  @override
  Widget build(BuildContext context) {
    // SafeArea：手机布局下避开底部的 Dock
    final l10n = context.l10n;
    return SafeArea(
      child: EmptyState(
        icon: AppIcons.musicNotes,
        title: l10n.common_comingSoon(l10n.music_title),
        message: l10n.music_description,
      ),
    );
  }
}
