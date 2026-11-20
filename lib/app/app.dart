import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/router.dart';
import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/theme/app_defaults.dart';
import 'package:mosaic/design/theme/app_theme.dart';
import 'package:mosaic/design/theme/appearance.dart';
import 'package:mosaic/design/tokens/motion.dart';

/// Mosaic 的根组件：根据外观设置生成浅色/深色主题，挂上路由。
///
/// 路由由模块清单生成（见 router.dart）；之后会接入响应式外壳（P1-5）。
class MosaicApp extends ConsumerWidget {
  const MosaicApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appearance = ref.watch(appearanceProvider);
    final router = ref.watch(routerProvider);
    final formFactor = currentFormFactor;
    // 窗口材质（P1-6）和背景图（P1-7）还没做，窗口是不透明的，所以透明度先不生效
    const seeThrough = false;

    return MaterialApp.router(
      title: 'Mosaic',
      debugShowCheckedModeBanner: false,
      routerConfig: router,
      themeMode: appearance.themeMode,
      theme: AppTheme.build(
        brightness: Brightness.light,
        settings: appearance,
        formFactor: formFactor,
        seeThrough: seeThrough,
      ),
      darkTheme: AppTheme.build(
        brightness: Brightness.dark,
        settings: appearance,
        formFactor: formFactor,
        seeThrough: seeThrough,
      ),
      themeAnimationDuration: AppMotion.standard,
      themeAnimationCurve: AppMotion.standardCurve,
      builder: (context, child) =>
          AppDefaults(child: child ?? const SizedBox.shrink()),
    );
  }
}
