import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/core/platform/window/desktop_window.dart';
import 'package:mosaic/design/components/color_swatch.dart';
import 'package:mosaic/design/components/segmented_control.dart';
import 'package:mosaic/design/components/settings_rows.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/theme/appearance.dart';
import 'package:mosaic/design/tokens/accent_presets.dart';
import 'package:mosaic/design/tokens/controls.dart';
import 'package:mosaic/design/tokens/glass.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/radii.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/modules/settings/ui/widgets/accent_picker_sheet.dart';

/// 「外观」分组：外观模式、强调色、浮层毛玻璃、圆角大小、界面密度、窗口按钮。
class AppearanceSection extends ConsumerWidget {
  const AppearanceSection({super.key});

  static const Map<AccentPreset, String> accentNames = {
    AccentPreset.blue: '蓝',
    AccentPreset.indigo: '靛',
    AccentPreset.purple: '紫',
    AccentPreset.pink: '粉',
    AccentPreset.red: '红',
    AccentPreset.orange: '橙',
    AccentPreset.yellow: '黄',
    AccentPreset.green: '绿',
    AccentPreset.teal: '青',
    AccentPreset.graphite: '石墨',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final mobile = t.formFactor == FormFactor.mobile;
    final s = ref.watch(appearanceProvider);
    final controller = ref.read(appearanceProvider.notifier);
    void update(AppearanceSettings Function(AppearanceSettings) change) =>
        controller.update(change);
    void preview(AppearanceSettings Function(AppearanceSettings) change) =>
        controller.preview(change);

    final window = ref.watch(desktopWindowProvider);
    // 窗口按钮只在自己画按钮的系统上能选（Windows、Linux）；macOS 始终用系统的红绿灯
    final showWindowControls = window != null && !window.usesNativeButtons;
    final sizes = ControlSizes.of(t.formFactor);
    final custom = !AccentPreset.values.any((p) => p.color == s.accent);

    return SettingsGroup(
      title: '外观',
      children: [
        SettingsRow(
          label: '外观模式',
          trailing: SegmentedControl<ThemeMode>(
            segments: const [
              AppSegment(value: ThemeMode.light, label: '浅色'),
              AppSegment(value: ThemeMode.dark, label: '深色'),
              AppSegment(value: ThemeMode.system, label: '跟随系统'),
            ],
            selected: s.themeMode,
            onChanged: (v) => update((s) => s.copyWith(themeMode: v)),
          ),
        ),
        SettingsRow(
          label: '强调色',
          stacked: mobile,
          trailing: Wrap(
            spacing: sizes.swatchGap,
            runSpacing: sizes.swatchGap,
            children: [
              for (final preset in AccentPreset.values)
                AppColorSwatch(
                  color: preset.color,
                  semanticLabel: '强调色：${accentNames[preset]}',
                  selected: s.accent == preset.color,
                  onTap: () => update((s) => s.copyWith(accent: preset.color)),
                ),
              // 自定义：选过自定义颜色时显示那个颜色，否则是带 + 的灰色块
              AppColorSwatch(
                color: custom ? s.accent : t.colors.fill,
                semanticLabel: '自定义强调色',
                selected: custom,
                onTap: () async {
                  final picked = await showAccentPickerSheet(context, s.accent);
                  if (picked != null) {
                    update((s) => s.copyWith(accent: picked));
                  }
                },
                child: custom
                    ? null
                    : Icon(
                        AppIcons.plus,
                        size: AppIconSizes.list,
                        color: t.colors.textSecondary,
                      ),
              ),
            ],
          ),
        ),
        SettingsSliderRow(
          label: '浮层毛玻璃',
          description: '侧栏、Dock、播放条和弹窗；调到 0 就是「降低透明度」',
          value: s.glassStrength,
          min: AppGlass.minStrength,
          max: AppGlass.maxStrength,
          step: 1,
          format: (v) => '${v.round()}',
          onPreview: (v) => preview((s) => s.copyWith(glassStrength: v)),
          onCommit: (v) => update((s) => s.copyWith(glassStrength: v)),
        ),
        SettingsSliderRow(
          label: '圆角大小',
          value: s.cornerScale,
          min: AppRadii.minScale,
          max: AppRadii.maxScale,
          step: 0.05,
          format: (v) => '${(v * 100).round()}%',
          onPreview: (v) => preview((s) => s.copyWith(cornerScale: v)),
          onCommit: (v) => update((s) => s.copyWith(cornerScale: v)),
        ),
        SettingsRow(
          label: '界面密度',
          trailing: SegmentedControl<UiDensity>(
            segments: const [
              AppSegment(value: UiDensity.comfortable, label: '舒适'),
              AppSegment(value: UiDensity.compact, label: '紧凑'),
            ],
            selected: s.density,
            onChanged: (v) => update((s) => s.copyWith(density: v)),
          ),
        ),
        if (showWindowControls)
          SettingsRow(
            label: '窗口按钮',
            description: '只影响 Windows；Mac 上始终用系统的红绿灯',
            trailing: SegmentedControl<WindowControlsStyle>(
              segments: const [
                AppSegment(value: WindowControlsStyle.macDots, label: 'mac 圆点'),
                AppSegment(
                  value: WindowControlsStyle.windows,
                  label: 'Windows 原生',
                ),
              ],
              selected: s.windowControls,
              onChanged: (v) => update((s) => s.copyWith(windowControls: v)),
            ),
          ),
      ],
    );
  }
}
