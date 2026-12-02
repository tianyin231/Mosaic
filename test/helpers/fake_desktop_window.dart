import 'package:flutter/foundation.dart';

import 'package:mosaic/core/platform/window/desktop_window.dart';

/// 测试用的假窗口：记录被调用了什么，[supported] 决定哪些材质「系统支持」。
class FakeDesktopWindow implements DesktopWindow {
  FakeDesktopWindow({
    this.usesNativeButtons = false,
    this.supported = const {
      WindowMaterial.mica,
      WindowMaterial.acrylic,
      WindowMaterial.transparent,
    },
  });

  @override
  final bool usesNativeButtons;

  final Set<WindowMaterial> supported;
  final ValueNotifier<bool> _maximized = ValueNotifier(false);
  final List<String> calls = [];
  final List<(WindowMaterial, bool)> materialRequests = [];

  /// 每次设置材质时先调用它（测试可以借此检查那一刻界面的状态）
  void Function(WindowMaterial material)? onSetMaterial;

  @override
  ValueListenable<bool> get maximized => _maximized;

  @override
  Future<void> minimize() async => calls.add('minimize');

  @override
  Future<void> toggleMaximize() async {
    calls.add('toggleMaximize');
    _maximized.value = !_maximized.value;
  }

  @override
  Future<void> close() async => calls.add('close');

  @override
  Future<void> bringToFront() async => calls.add('bringToFront');

  @override
  Future<void> startDragging() async => calls.add('startDragging');

  @override
  Future<WindowMaterial> setMaterial(
    WindowMaterial material, {
    required bool dark,
  }) async {
    onSetMaterial?.call(material);
    materialRequests.add((material, dark));
    return supported.contains(material) ? material : WindowMaterial.opaque;
  }
}
