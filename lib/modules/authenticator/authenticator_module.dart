import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/design/components/empty_state.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/l10n/l10n.dart';

/// 验证器模块（占位）：Phase 5 开始做，现在只有一个「即将推出」页面。
///
/// 先放在这里，是为了让外壳（侧栏、Dock）有真实的入口可以检查效果（P1-5 时用户决定的）。
/// id `authenticator` 是正式的，以后不改。
class AuthenticatorModule extends AppModule {
  const AuthenticatorModule();

  @override
  String get id => 'authenticator';

  @override
  String title(BuildContext context) => context.l10n.authenticator_title;

  @override
  String? description(BuildContext context) =>
      context.l10n.authenticator_description;

  @override
  IconData get icon => AppIcons.shieldCheck;

  @override
  IconData get selectedIcon => AppIcons.shieldCheckFill;

  @override
  List<RouteBase> get routes => [
    GoRoute(
      path: '/authenticator',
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
        icon: AppIcons.shieldCheck,
        title: l10n.common_comingSoon(l10n.authenticator_title),
        message: l10n.authenticator_description,
      ),
    );
  }
}
