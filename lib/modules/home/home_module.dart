import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/home/ui/pages/home_page.dart';

/// 首页模块（docs/modules/home.md）：问候语 + 各模块的小组件。
///
/// 自己不带小组件（以前的「快捷入口」和导航重复，UI-4 去掉了）。
///
/// 核心模块，不能关闭；在导航里固定在最上面。
class HomeModule extends AppModule {
  const HomeModule();

  @override
  String get id => 'home';

  @override
  String title(BuildContext context) => context.l10n.home_title;

  @override
  String? description(BuildContext context) => context.l10n.home_description;

  @override
  IconData get icon => AppIcons.house;

  @override
  IconData get selectedIcon => AppIcons.houseFill;

  @override
  bool get canDisable => false;

  @override
  NavPin get navPin => NavPin.top;

  @override
  List<RouteBase> get routes => [
    GoRoute(path: '/home', builder: (context, state) => const HomePage()),
  ];
}
