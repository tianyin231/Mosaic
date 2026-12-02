import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:screen_retriever/screen_retriever.dart';
import 'package:window_manager/window_manager.dart';

import 'package:mosaic/core/log/log.dart';
import 'package:mosaic/core/platform/platform_info.dart';
import 'package:mosaic/core/platform/window/desktop_window.dart';
import 'package:mosaic/core/platform/window/window_bounds.dart';
import 'package:mosaic/core/services/settings/settings.dart';

/// 真正的桌面窗口（Windows / macOS / Linux），基于 window_manager 0.5（ADR-0006）。
///
/// - 隐藏系统标题栏，标题栏和窗口按钮由外壳自己画（app/shell/window_controls.dart）
/// - 记住窗口位置、大小和是否最大化（设置键 `shell.windowBounds`）；
///   上次的位置不在任何屏幕上时（比如拔掉了外接显示器），回到屏幕中间
/// - 窗口材质（云母、亚克力、透明）由 Windows 端的原生代码实现：windows/runner/window_effect.cpp
class NativeDesktopWindow with WindowListener implements DesktopWindow {
  NativeDesktopWindow._(this._settings);

  static const MethodChannel _effectChannel = MethodChannel(
    'mosaic/window_effect',
  );

  /// 设置键（在 `shell` 命名空间里）
  static const String boundsKey = 'windowBounds';

  static const Size defaultSize = Size(1200, 800);

  /// 最小尺寸：再小就放不下手机布局了
  static const Size minimumSize = Size(360, 480);

  /// 拖动、缩放停下来多久后保存位置
  static const Duration _saveDelay = Duration(milliseconds: 500);

  /// 系统换材质和 Flutter 出画面是两条线，各自要一两帧才真正显示到屏幕上
  static const Duration _compositorDelay = Duration(milliseconds: 50);

  final ScopedSettings _settings;
  final ValueNotifier<bool> _maximized = ValueNotifier(false);
  final _log = appLogger('window');
  Timer? _saveTimer;

  /// 启动时（runApp 之前）调用：隐藏系统标题栏、恢复上次的位置和大小，然后显示窗口。
  ///
  /// Windows 端的原生代码不再自己显示窗口（见 windows/runner/flutter_window.cpp），
  /// 所以这里不管成功失败，最后**一定会**显示窗口。
  static Future<NativeDesktopWindow> setUp(ScopedSettings settings) async {
    final window = NativeDesktopWindow._(settings);
    try {
      await windowManager.ensureInitialized();
      final saved = WindowBounds.decode(settings.getStringList(boundsKey));
      final restored = saved == null
          ? null
          : WindowBounds.fitToScreens(saved.rect, await _screens());
      await windowManager.waitUntilReadyToShow(
        WindowOptions(
          size: defaultSize,
          minimumSize: minimumSize,
          center: true,
          title: 'Mosaic',
          titleBarStyle: TitleBarStyle.hidden,
          // macOS 保留系统的红绿灯按钮（Phase 7 再细调），其他系统由我们自己画
          windowButtonVisibility: PlatformInfo.isMacOS,
          backgroundColor: const Color(0x00000000),
        ),
      );
      if (restored != null) await windowManager.setBounds(restored);
      if (saved?.maximized ?? false) await windowManager.maximize();
      window._maximized.value = await windowManager.isMaximized();
      windowManager.addListener(window);
    } catch (e, s) {
      window._log.severe('窗口初始化失败，使用系统默认的窗口', e, s);
    } finally {
      await windowManager.show();
      await windowManager.focus();
    }
    return window;
  }

  static Future<List<Rect>> _screens() async {
    final displays = await screenRetriever.getAllDisplays();
    return [
      for (final d in displays)
        (d.visiblePosition ?? Offset.zero) & (d.visibleSize ?? d.size),
    ];
  }

  @override
  bool get usesNativeButtons => PlatformInfo.isMacOS;

  @override
  ValueListenable<bool> get maximized => _maximized;

  @override
  Future<void> minimize() => windowManager.minimize();

  @override
  Future<void> toggleMaximize() async {
    if (await windowManager.isMaximized()) {
      await windowManager.unmaximize();
    } else {
      await windowManager.maximize();
    }
  }

  @override
  Future<void> close() => windowManager.close();

  @override
  Future<void> bringToFront() async {
    if (await windowManager.isMinimized()) await windowManager.restore();
    await windowManager.show();
    await windowManager.focus();
  }

  @override
  Future<void> startDragging() => windowManager.startDragging();

  @override
  Future<WindowMaterial> setMaterial(
    WindowMaterial material, {
    required bool dark,
  }) async {
    // macOS 用 vibrancy，Phase 7 再做；Linux 不支持
    if (!PlatformInfo.isWindows) return WindowMaterial.opaque;
    try {
      // 去掉材质之前，等 App 刚画的实色底真正显示出来
      if (material == WindowMaterial.opaque) {
        await Future<void>.delayed(_compositorDelay);
      }
      final applied = await _effectChannel.invokeMethod<String>('setEffect', {
        'effect': switch (material) {
          WindowMaterial.opaque => 'none',
          WindowMaterial.mica => 'mica',
          WindowMaterial.acrylic => 'acrylic',
          WindowMaterial.transparent => 'transparent',
        },
        'dark': dark,
      });
      final result = switch (applied) {
        'mica' => WindowMaterial.mica,
        'acrylic' => WindowMaterial.acrylic,
        'transparent' => WindowMaterial.transparent,
        _ => WindowMaterial.opaque,
      };
      // 设了材质：等它真正显示出来再返回，App 拿到结果才变透明
      if (result != WindowMaterial.opaque) {
        await Future<void>.delayed(_compositorDelay);
      }
      return result;
    } on Exception catch (e, s) {
      _log.warning('设置窗口材质失败，使用不透明窗口', e, s);
      return WindowMaterial.opaque;
    }
  }

  // ---------- 记住位置和大小 ----------

  @override
  void onWindowMaximize() {
    _maximized.value = true;
    _scheduleSave();
  }

  @override
  void onWindowUnmaximize() {
    _maximized.value = false;
    _scheduleSave();
  }

  @override
  void onWindowResized() => _scheduleSave();

  @override
  void onWindowMoved() => _scheduleSave();

  @override
  void onWindowResize() => _scheduleSave();

  @override
  void onWindowMove() => _scheduleSave();

  void _scheduleSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(_saveDelay, () => unawaited(_save()));
  }

  Future<void> _save() async {
    try {
      if (await windowManager.isMinimized() ||
          await windowManager.isFullScreen()) {
        return;
      }
      final maximized = await windowManager.isMaximized();
      final previous = WindowBounds.decode(_settings.getStringList(boundsKey));
      // 最大化时保留「还原后的位置和大小」，只记下最大化了
      final rect = maximized && previous != null
          ? previous.rect
          : await windowManager.getBounds();
      await _settings.setStringList(
        boundsKey,
        WindowBounds(rect, maximized: maximized).encode(),
      );
    } catch (e, s) {
      _log.warning('保存窗口位置失败', e, s);
    }
  }
}
