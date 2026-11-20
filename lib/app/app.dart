import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/router.dart';
import 'package:mosaic/app/theme_crossfade.dart';
import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/theme/app_defaults.dart';
import 'package:mosaic/design/theme/app_theme.dart';
import 'package:mosaic/design/theme/appearance.dart';

/// Mosaic 的根组件：根据外观设置生成浅色/深色主题，挂上路由。
///
/// 路由由模块清单生成（见 router.dart），外壳在 app/shell/ 里。
class MosaicApp extends ConsumerStatefulWidget {
  const MosaicApp({super.key});

  @override
  ConsumerState<MosaicApp> createState() => _MosaicAppState();
}

class _MosaicAppState extends ConsumerState<MosaicApp>
    with WidgetsBindingObserver {
  final GlobalKey<ThemeCrossfadeState> _crossfade = GlobalKey();
  AppearanceSettings? _themesFor;
  late ThemeData _light;
  late ThemeData _dark;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// 跟随系统时，系统切换了浅色/深色：在界面换色之前拍下旧画面
  @override
  void didChangePlatformBrightness() {
    if (ref.read(appearanceProvider).themeMode == ThemeMode.system) {
      _crossfade.currentState?.captureBeforeChange();
    }
  }

  /// 外观设置变了才重新生成主题；没变时传同一个主题对象，别的原因引起的重建不会白白换主题。
  void _updateThemes(AppearanceSettings appearance) {
    if (appearance == _themesFor) return;
    _themesFor = appearance;
    // 窗口材质（P1-6）和背景图（P1-7）还没做，窗口是不透明的，所以透明度先不生效
    const seeThrough = false;
    final formFactor = currentFormFactor;
    _light = AppTheme.build(
      brightness: Brightness.light,
      settings: appearance,
      formFactor: formFactor,
      seeThrough: seeThrough,
    );
    _dark = AppTheme.build(
      brightness: Brightness.dark,
      settings: appearance,
      formFactor: formFactor,
      seeThrough: seeThrough,
    );
  }

  @override
  Widget build(BuildContext context) {
    // 颜色要变（浅色/深色、强调色）时，在重建之前拍下旧画面，换色后淡出。
    // 密度、圆角、毛玻璃这些直接生效，不做过渡
    ref.listen(appearanceProvider, (previous, next) {
      if (previous == null) return;
      if (previous.themeMode != next.themeMode ||
          previous.accent != next.accent) {
        _crossfade.currentState?.captureBeforeChange();
      }
    });
    final appearance = ref.watch(appearanceProvider);
    final router = ref.watch(routerProvider);
    _updateThemes(appearance);

    return MaterialApp.router(
      title: 'Mosaic',
      debugShowCheckedModeBanner: false,
      routerConfig: router,
      themeMode: appearance.themeMode,
      theme: _light,
      darkTheme: _dark,
      // 不用自带的主题渐变（每帧都要重建整个界面），过渡由 ThemeCrossfade 负责
      themeAnimationDuration: Duration.zero,
      builder: (context, child) => ThemeCrossfade(
        key: _crossfade,
        child: AppDefaults(child: child ?? const SizedBox.shrink()),
      ),
    );
  }
}
