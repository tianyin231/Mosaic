import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/core/platform/window/desktop_window.dart';
import 'package:mosaic/core/services/settings/settings.dart';
import 'package:mosaic/design/tokens/accent_presets.dart';
import 'package:mosaic/design/tokens/backgrounds.dart';
import 'package:mosaic/design/tokens/colors.dart';
import 'package:mosaic/design/tokens/glass.dart';
import 'package:mosaic/design/tokens/radii.dart';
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
    this.background = AppBackground.none,
    this.backgroundBlur = AppBackgrounds.defaultBlur,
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

  /// 背景图，默认没有（DESIGN.md 7.2）
  final AppBackground background;

  /// 背景图模糊，0–40，默认 16。只模糊背景图
  final double backgroundBlur;

  AppearanceSettings copyWith({
    ThemeMode? themeMode,
    Color? accent,
    double? glassStrength,
    double? cornerScale,
    UiDensity? density,
    double? transparency,
    WindowMaterial? windowMaterial,
    WindowControlsStyle? windowControls,
    AppBackground? background,
    double? backgroundBlur,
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
      background: background ?? this.background,
      backgroundBlur: backgroundBlur ?? this.backgroundBlur,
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
      other.windowControls == windowControls &&
      other.background == background &&
      other.backgroundBlur == backgroundBlur;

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
    background,
    backgroundBlur,
  );
}

/// 当前的外观设置，改了马上生效；保存在设置的 `shell` 命名空间里，重启后恢复。
final appearanceProvider =
    NotifierProvider<AppearanceController, AppearanceSettings>(
      AppearanceController.new,
    );

class AppearanceController extends Notifier<AppearanceSettings> {
  ScopedSettings get _settings =>
      ref.read(settingsServiceProvider).scope('shell');

  @override
  AppearanceSettings build() => AppearanceStore.restore(
    ref.watch(settingsServiceProvider).scope('shell'),
  );

  /// 修改外观设置并保存，比如 `update((s) => s.copyWith(accent: AccentPreset.green.color))`。
  Future<void> update(
    AppearanceSettings Function(AppearanceSettings current) change,
  ) async {
    final next = change(state);
    state = next;
    await AppearanceStore.save(_settings, next);
  }

  /// 只改界面、不保存：拖动滑块时每一帧都用它，松手时再调用 [update] 保存。
  ///
  /// 这样拖动过程中不会每帧都写一次磁盘。
  void preview(AppearanceSettings Function(AppearanceSettings current) change) {
    state = change(state);
  }
}

/// 外观设置怎么存、怎么读（键名见 docs/modules/settings.md 第 5 节）。
///
/// 读的时候任何一项坏了（类型不对、超出范围、枚举名不认识），那一项就用默认值，不影响其他项。
abstract final class AppearanceStore {
  static const String themeModeKey = 'themeMode';
  static const String accentKey = 'accent';
  static const String glassStrengthKey = 'glassStrength';
  static const String cornerScaleKey = 'cornerScale';
  static const String densityKey = 'density';
  static const String transparencyKey = 'transparency';
  static const String windowMaterialKey = 'windowMaterial';
  static const String windowControlsKey = 'windowControls';
  static const String backgroundKey = 'background';
  static const String backgroundBlurKey = 'backgroundBlur';

  static AppearanceSettings restore(ScopedSettings s) {
    const d = AppearanceSettings();
    final accent = s.getInt(accentKey);
    return AppearanceSettings(
      themeMode: _enum(
        ThemeMode.values,
        s.getString(themeModeKey),
        d.themeMode,
      ),
      accent: accent == null ? d.accent : Color(accent | 0xFF000000),
      glassStrength: _range(
        s.getDouble(glassStrengthKey),
        AppGlass.minStrength,
        AppGlass.maxStrength,
        d.glassStrength,
      ),
      cornerScale: _range(
        s.getDouble(cornerScaleKey),
        AppRadii.minScale,
        AppRadii.maxScale,
        d.cornerScale,
      ),
      density: _enum(UiDensity.values, s.getString(densityKey), d.density),
      transparency: _range(
        s.getDouble(transparencyKey),
        AppColors.minTransparency,
        AppColors.maxTransparency,
        d.transparency,
      ),
      windowMaterial: _enum(
        WindowMaterial.values,
        s.getString(windowMaterialKey),
        d.windowMaterial,
      ),
      windowControls: _enum(
        WindowControlsStyle.values,
        s.getString(windowControlsKey),
        d.windowControls,
      ),
      background: _enum(
        AppBackground.values,
        s.getString(backgroundKey),
        d.background,
      ),
      backgroundBlur: _range(
        s.getDouble(backgroundBlurKey),
        AppBackgrounds.minBlur,
        AppBackgrounds.maxBlur,
        d.backgroundBlur,
      ),
    );
  }

  static Future<void> save(ScopedSettings s, AppearanceSettings a) async {
    await Future.wait([
      s.setString(themeModeKey, a.themeMode.name),
      s.setInt(accentKey, a.accent.toARGB32()),
      s.setDouble(glassStrengthKey, a.glassStrength),
      s.setDouble(cornerScaleKey, a.cornerScale),
      s.setString(densityKey, a.density.name),
      s.setDouble(transparencyKey, a.transparency),
      s.setString(windowMaterialKey, a.windowMaterial.name),
      s.setString(windowControlsKey, a.windowControls.name),
      s.setString(backgroundKey, a.background.name),
      s.setDouble(backgroundBlurKey, a.backgroundBlur),
    ]);
  }

  static T _enum<T extends Enum>(List<T> values, String? name, T fallback) =>
      values.where((v) => v.name == name).firstOrNull ?? fallback;

  static double _range(double? value, double min, double max, double fallback) {
    if (value == null || value.isNaN || value < min || value > max) {
      return fallback;
    }
    return value;
  }
}
