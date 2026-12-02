import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/commands/global_shortcuts.dart';
import 'package:mosaic/app/plugins/plugin_folders.dart';
import 'package:mosaic/app/plugins/plugin_notifications.dart';
import 'package:mosaic/app/router.dart';
import 'package:mosaic/app/shell/background_layer.dart';
import 'package:mosaic/app/theme_crossfade.dart';
import 'package:mosaic/core/log/log.dart';
import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/core/platform/window/desktop_window.dart';
import 'package:mosaic/core/services/background_image.dart';
import 'package:mosaic/core/services/notifications/system_notifications.dart';
import 'package:mosaic/design/theme/app_defaults.dart';
import 'package:mosaic/design/theme/app_theme.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/theme/appearance.dart';
import 'package:mosaic/l10n/l10n.dart';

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
  (AppearanceSettings, WindowBackdrop)? _themesFor;
  late ThemeData _light;
  late ThemeData _dark;

  /// 系统实际用上的窗口材质（不支持时会退回不透明）
  WindowMaterial _appliedMaterial = WindowMaterial.opaque;
  (WindowMaterial, bool)? _requestedMaterial;
  Future<void> _materialQueue = Future<void>.value();
  final _log = appLogger('app');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // 第一帧之后再接上插件的通知：清理、点了通知打开插件；盯着连接的文件夹（不占启动时间）
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        ref.read(pluginNotificationHostProvider).start().catchError((
          Object e,
          StackTrace s,
        ) {
          _log.warning('插件通知启动失败', e, s);
        }),
      );
      unawaited(
        ref.read(systemNotificationsProvider).initialized.then((_) {
          if (mounted) _refreshMaterial();
        }),
      );
      // 开发模式：盯着插件连接的文件夹，改了自动重新装上（P4-5b）
      ref.read(pluginFolderWatcherProvider);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// 系统切换了浅色/深色：跟随系统时在界面换色之前拍下旧画面；窗口材质的底色也要跟着换
  @override
  void didChangePlatformBrightness() {
    if (ref.read(appearanceProvider).themeMode == ThemeMode.system) {
      _crossfade.currentState?.captureBeforeChange();
    }
    setState(() {});
  }

  bool _isDark(ThemeMode mode) => switch (mode) {
    ThemeMode.light => false,
    ThemeMode.dark => true,
    ThemeMode.system =>
      WidgetsBinding.instance.platformDispatcher.platformBrightness ==
          Brightness.dark,
  };

  /// 把窗口材质交给系统（只在电脑上）。设置或浅色/深色变了才重新设置。
  ///
  /// 请求排队一个一个处理，免得前一个还没设完，后一个先到了系统那边。
  void _syncWindowMaterial(AppearanceSettings appearance) {
    final window = ref.read(desktopWindowProvider);
    if (window == null) return;
    // 有背景图时背景图把桌面整个盖住了，系统材质看不见，直接关掉省资源（用户选的材质还保留着，
    // 背景图选回「无」就恢复）
    final material =
        hasBackground(appearance, ref.read(backgroundImageProvider))
        ? WindowMaterial.opaque
        : appearance.windowMaterial;
    final request = (material, _isDark(appearance.themeMode));
    if (request == _requestedMaterial) return;
    _requestedMaterial = request;
    _materialQueue = _materialQueue
        .then((_) => _applyMaterial(window, request))
        .catchError((Object e, StackTrace s) {
          _log.warning('切换窗口材质失败', e, s);
        });
  }

  Future<void> _applyMaterial(
    DesktopWindow window,
    (WindowMaterial, bool) request,
  ) async {
    // 排队期间又有了更新的请求：这个不用设了
    if (!mounted || _requestedMaterial != request) return;
    // 要变成不透明：先让 App 画实色底，等这一帧画出来再去掉系统材质。
    // 反过来（变成透出桌面）时，系统材质先设好，App 拿到结果后才变透明。
    // 这样窗口任何时候都不会「既没有材质、App 又画透明」，不会闪黑
    if (request.$1 == WindowMaterial.opaque &&
        _appliedMaterial != WindowMaterial.opaque) {
      setState(() => _appliedMaterial = WindowMaterial.opaque);
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
    }
    final applied = await window.setMaterial(request.$1, dark: request.$2);
    // 不管有没有更新的请求，都记下系统现在真正的状态，下一个请求以它为准
    if (mounted && applied != _appliedMaterial) {
      setState(() => _appliedMaterial = applied);
    }
  }

  /// 把现在的窗口材质重新交给系统一遍：先按相反的深浅色设一次，再设回来。
  ///
  /// Windows 上初始化系统通知（启动时有插件通知记录就会做，会卡住界面线程一会儿）之后，
  /// 系统材质会丢掉，透明的地方露出黑底，浅色界面像蒙了一层深色。原因没查清；
  /// 用户手动切一次深色再切回来就好了，这里替他做同样的事
  void _refreshMaterial() {
    final window = ref.read(desktopWindowProvider);
    final request = _requestedMaterial;
    if (window == null || request == null) return;
    _materialQueue = _materialQueue
        .then((_) async {
          // 排队期间又换过材质（那次已经重新设过了），或者现在是不透明的：不用刷新
          if (!mounted ||
              _requestedMaterial != request ||
              _appliedMaterial == WindowMaterial.opaque) {
            return;
          }
          _log.fine('重新设一遍窗口材质');
          await window.setMaterial(request.$1, dark: !request.$2);
          await window.setMaterial(request.$1, dark: request.$2);
        })
        .catchError((Object e, StackTrace s) {
          _log.warning('重新设置窗口材质失败', e, s);
        });
  }

  /// 外观设置或窗口材质变了才重新生成主题；没变时传同一个主题对象，别的原因引起的重建不会白白换主题。
  void _updateThemes(AppearanceSettings appearance) {
    // 有背景图时最底下是背景图；否则窗口能透出桌面（材质不是「不透明」）时是桌面。
    // 两种情况透明度才生效（DESIGN.md 7.2）
    final backdrop =
        hasBackground(appearance, ref.watch(backgroundImageProvider))
        ? WindowBackdrop.image
        : _appliedMaterial == WindowMaterial.opaque
        ? WindowBackdrop.solid
        : WindowBackdrop.desktop;
    final key = (appearance, backdrop);
    if (key == _themesFor) return;
    _themesFor = key;
    final formFactor = currentFormFactor;
    _light = AppTheme.build(
      brightness: Brightness.light,
      settings: appearance,
      formFactor: formFactor,
      backdrop: backdrop,
    );
    _dark = AppTheme.build(
      brightness: Brightness.dark,
      settings: appearance,
      formFactor: formFactor,
      backdrop: backdrop,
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
    _syncWindowMaterial(appearance);
    _updateThemes(appearance);

    return MaterialApp.router(
      title: 'Mosaic',
      debugShowCheckedModeBanner: false,
      routerConfig: router,
      themeMode: appearance.themeMode,
      theme: _light,
      darkTheme: _dark,
      // 只有中文（P1-11）。系统是别的语言时也显示中文
      locale: appSupportedLocales.first,
      supportedLocales: appSupportedLocales,
      localizationsDelegates: appLocalizationsDelegates,
      // 不用自带的主题渐变（每帧都要重建整个界面），过渡由 ThemeCrossfade 负责
      themeAnimationDuration: Duration.zero,
      builder: (context, child) => ThemeCrossfade(
        key: _crossfade,
        child: AppDefaults(
          child: GlobalShortcuts(child: child ?? const SizedBox.shrink()),
        ),
      ),
    );
  }
}
