import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/core/platform/window/desktop_window.dart';
import 'package:mosaic/design/tokens/accent_presets.dart';
import 'package:mosaic/design/tokens/spacing.dart';

/// 窗口按钮的样子（DESIGN.md 第 11 节）。枚举名会用来保存设置，定下来就不要改。
enum WindowControlsStyle {
  /// 左上角三个彩色圆点（关闭、最小化、最大化），默认
  macDots,

  /// 右上角 Windows 风格的三个按钮
  windows,
}

/// 外观设置：设置页里「外观」和「透明度」相关的几项（DESIGN.md 第 2、4、5、7 节）。
///
/// 只放纯数据，方便以后保存、导出成主题文件（见 ROADMAP 想法池）。
/// 数值超出范围时，算 tokens 的地方会自动限制到合法范围。
@immutable
class AppearanceSettings {
  const AppearanceSettings({
    this.themeMode = ThemeMode.system,
    this.accent = defaultAccent,
    this.glassStrength = 60,
    this.cornerScale = 1.0,
    this.density = UiDensity.comfortable,
    this.transparency = 0.30,
    this.windowMaterial = WindowMaterial.acrylic,
    this.windowControls = WindowControlsStyle.macDots,
  });

  static const Color defaultAccent = Color(0xFF0A7AFF);

  /// 浅色 / 深色 / 跟随系统，默认跟随系统
  final ThemeMode themeMode;

  /// 强调色，默认蓝（预设见 [AccentPreset]）
  final Color accent;

  /// 浮层毛玻璃强度，0–100，默认 60
  final double glassStrength;

  /// 圆角大小，0.5–1.6，默认 1.0
  final double cornerScale;

  /// 界面密度，默认舒适
  final UiDensity density;

  /// 透明度，0–0.9，默认 0.3。窗口不透明又没有背景图时不起作用（DESIGN.md 7.2）
  final double transparency;

  /// 窗口材质（只在电脑上有），默认亚克力（DESIGN.md 7.3）
  final WindowMaterial windowMaterial;

  /// 窗口按钮的样子（只在 Windows 和 Linux 上有；macOS 始终用系统的红绿灯）
  final WindowControlsStyle windowControls;

  AppearanceSettings copyWith({
    ThemeMode? themeMode,
    Color? accent,
    double? glassStrength,
    double? cornerScale,
    UiDensity? density,
    double? transparency,
    WindowMaterial? windowMaterial,
    WindowControlsStyle? windowControls,
  }) {
    return AppearanceSettings(
      themeMode: themeMode ?? this.themeMode,
      accent: accent ?? this.accent,
      glassStrength: glassStrength ?? this.glassStrength,
      cornerScale: cornerScale ?? this.cornerScale,
      density: density ?? this.density,
      transparency: transparency ?? this.transparency,
      windowMaterial: windowMaterial ?? this.windowMaterial,
      windowControls: windowControls ?? this.windowControls,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AppearanceSettings &&
      other.themeMode == themeMode &&
      other.accent == accent &&
      other.glassStrength == glassStrength &&
      other.cornerScale == cornerScale &&
      other.density == density &&
      other.transparency == transparency &&
      other.windowMaterial == windowMaterial &&
      other.windowControls == windowControls;

  @override
  int get hashCode => Object.hash(
    themeMode,
    accent,
    glassStrength,
    cornerScale,
    density,
    transparency,
    windowMaterial,
    windowControls,
  );
}

/// 当前的外观设置。
///
/// P1-2 先只提供默认值；P1-7 做设置页时接上持久化保存。
final appearanceProvider =
    NotifierProvider<AppearanceController, AppearanceSettings>(
      AppearanceController.new,
    );

class AppearanceController extends Notifier<AppearanceSettings> {
  @override
  AppearanceSettings build() => const AppearanceSettings();

  /// 修改外观设置，比如 `update((s) => s.copyWith(accent: AccentPreset.green.color))`。
  void update(AppearanceSettings Function(AppearanceSettings current) change) {
    state = change(state);
  }
}
