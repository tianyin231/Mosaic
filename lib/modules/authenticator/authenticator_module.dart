import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/design/components/empty_state.dart';
import 'package:mosaic/design/icons/app_icons.dart';

/// 验证器模块（占位）：Phase 5 开始做，现在只有一个「即将推出」页面。
///
/// 先放在这里，是为了让外壳（侧栏、Dock）有真实的入口可以检查效果（P1-5 时用户决定的）。
/// id `authenticator` 是正式的，以后不改。
class AuthenticatorModule extends AppModule {
  const AuthenticatorModule();

  @override
  String get id => 'authenticator';

  @override
  String title(BuildContext context) => '验证器';

  @override
  String? description(BuildContext context) => '两步验证码，加密保存在本机，不联网';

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
    return const SafeArea(
      child: EmptyState(
        icon: AppIcons.shieldCheck,
        title: '验证器 · 即将推出',
        message: '两步验证码，加密保存在本机，不联网',
      ),
    );
  }
}
