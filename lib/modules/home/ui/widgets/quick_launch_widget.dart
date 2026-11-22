import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/core/module/module_providers.dart';
import 'package:mosaic/design/components/home_widget_card.dart';
import 'package:mosaic/design/components/pressable.dart';
import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/controls.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';

/// 能放进「快捷入口」的模块：打开着的、有页面的、不是固定位置的（首页、设置不放）
List<AppModule> quickLaunchModules(WidgetRef ref) => [
  for (final m in ref.watch(enabledModulesProvider))
    if (m.navPin == NavPin.none && m.routes.isNotEmpty) m,
];

/// 首页自带的小组件「快捷入口」：打开着的模块排成一排图标，点一下进入。
class QuickLaunchWidget extends ConsumerWidget {
  const QuickLaunchWidget({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return HomeWidgetCard(
      title: context.l10n.home_quickLaunch,
      child: Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: [
          for (final m in quickLaunchModules(ref)) _Shortcut(module: m),
        ],
      ),
    );
  }
}

class _Shortcut extends StatelessWidget {
  const _Shortcut({required this.module});

  final AppModule module;

  String get _path =>
      module.routes.whereType<GoRoute>().firstOrNull?.path ?? '/${module.id}';

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = t.colors;
    final title = module.title(context);
    return Pressable(
      onPressed: () => context.go(_path),
      semanticLabel: context.l10n.common_openModule(title),
      builder: (context, states) => FocusRing(
        visible: states.contains(WidgetState.focused),
        radius: t.radii.md,
        child: AnimatedSurface(
          stateKey: states.key,
          radius: t.radii.md,
          color: states.contains(WidgetState.hovered)
              ? c.fill
              : const Color(0x00000000),
          child: SizedBox(
            width: ControlSizes.shortcutWidth,
            // 读屏只读按钮的名字「打开 xx」，不再把下面的文字念一遍
            child: ExcludeSemantics(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                child: Column(
                  children: [
                    AppSurface(
                      radius: t.radii.md,
                      color: c.accentSoft,
                      child: SizedBox.square(
                        dimension: ControlSizes.shortcutIcon,
                        child: Icon(
                          module.icon,
                          size: AppIconSizes.toolbar,
                          color: c.accentInk,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.text.caption,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
