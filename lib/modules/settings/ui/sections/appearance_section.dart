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
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/settings/ui/widgets/accent_picker_sheet.dart';

/// 「外观」分组：外观模式、强调色、浮层毛玻璃、圆角大小、界面密度、窗口按钮。
class AppearanceSection extends ConsumerWidget {
  const AppearanceSection({super.key});

  /// 预设强调色的名字（读屏用）
  static String accentName(AppLocalizations l10n, AccentPreset preset) =>
      switch (preset) {
        AccentPreset.blue => l10n.settings_accentBlue,
        AccentPreset.indigo => l10n.settings_accentIndigo,
        AccentPreset.purple => l10n.settings_accentPurple,
        AccentPreset.pink => l10n.settings_accentPink,
        AccentPreset.red => l10n.settings_accentRed,
        AccentPreset.orange => l10n.settings_accentOrange,
        AccentPreset.yellow => l10n.settings_accentYellow,
        AccentPreset.green => l10n.settings_accentGreen,
        AccentPreset.teal => l10n.settings_accentTeal,
        AccentPreset.graphite => l10n.settings_accentGraphite,
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final l10n = context.l10n;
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
      title: l10n.settings_appearance,
      children: [
        SettingsRow(
          label: l10n.settings_themeMode,
          trailing: SegmentedControl<ThemeMode>(
            segments: [
              AppSegment(
                value: ThemeMode.light,
                label: l10n.settings_themeLight,
              ),
              AppSegment(value: ThemeMode.dark, label: l10n.settings_themeDark),
              AppSegment(
                value: ThemeMode.system,
                label: l10n.settings_themeSystem,
              ),
            ],
            selected: s.themeMode,
            onChanged: (v) => update((s) => s.copyWith(themeMode: v)),
          ),
        ),
        SettingsRow(
          label: l10n.settings_accent,
          stacked: mobile,
          trailing: Wrap(
            spacing: sizes.swatchGap,
            runSpacing: sizes.swatchGap,
            children: [
              for (final preset in AccentPreset.values)
                AppColorSwatch(
                  color: preset.color,
                  semanticLabel: l10n.settings_accentNamed(
                    accentName(l10n, preset),
                  ),
                  selected: s.accent == preset.color,
                  onTap: () => update((s) => s.copyWith(accent: preset.color)),
                ),
              // 自定义：选过自定义颜色时显示那个颜色，否则是带 + 的灰色块
              AppColorSwatch(
                color: custom ? s.accent : t.colors.fill,
                semanticLabel: l10n.settings_customAccent,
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
          label: l10n.settings_glass,
          description: l10n.settings_glassDescription,
          value: s.glassStrength,
          min: AppGlass.minStrength,
          max: AppGlass.maxStrength,
          step: 1,
          format: (v) => '${v.round()}',
          onPreview: (v) => preview((s) => s.copyWith(glassStrength: v)),
          onCommit: (v) => update((s) => s.copyWith(glassStrength: v)),
        ),
        SettingsSliderRow(
          label: l10n.settings_cornerScale,
          value: s.cornerScale,
          min: AppRadii.minScale,
          max: AppRadii.maxScale,
          step: 0.05,
          format: (v) => '${(v * 100).round()}%',
          onPreview: (v) => preview((s) => s.copyWith(cornerScale: v)),
          onCommit: (v) => update((s) => s.copyWith(cornerScale: v)),
        ),
        SettingsRow(
          label: l10n.settings_density,
          trailing: SegmentedControl<UiDensity>(
            segments: [
              AppSegment(
                value: UiDensity.comfortable,
                label: l10n.settings_densityComfortable,
              ),
              AppSegment(
                value: UiDensity.compact,
                label: l10n.settings_densityCompact,
              ),
            ],
            selected: s.density,
            onChanged: (v) => update((s) => s.copyWith(density: v)),
          ),
        ),
        if (showWindowControls)
          SettingsRow(
            label: l10n.settings_windowControls,
            description: l10n.settings_windowControlsDescription,
            trailing: SegmentedControl<WindowControlsStyle>(
              segments: [
                AppSegment(
                  value: WindowControlsStyle.macDots,
                  label: l10n.settings_windowControlsMac,
                ),
                AppSegment(
                  value: WindowControlsStyle.windows,
                  label: l10n.settings_windowControlsWindows,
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
