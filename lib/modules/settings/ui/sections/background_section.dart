import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/core/platform/window/desktop_window.dart';
import 'package:mosaic/core/services/background_image.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/segmented_control.dart';
import 'package:mosaic/design/components/settings_rows.dart';
import 'package:mosaic/design/components/toast.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/theme/appearance.dart';
import 'package:mosaic/design/tokens/backgrounds.dart';
import 'package:mosaic/design/tokens/colors.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/settings/data/image_picker.dart';
import 'package:mosaic/modules/settings/ui/widgets/crop_background_dialog.dart';

/// 「背景与透明」分组：窗口材质（只在电脑上）、背景图、背景图模糊、透明度（DESIGN.md 7.2）。
class BackgroundSection extends ConsumerStatefulWidget {
  const BackgroundSection({super.key});

  @override
  ConsumerState<BackgroundSection> createState() => _BackgroundSectionState();
}

class _BackgroundSectionState extends ConsumerState<BackgroundSection> {
  bool _picking = false;

  Future<void> _pickImage() async {
    setState(() => _picking = true);
    try {
      final bytes = await ref.read(pickImageProvider)(
        context.l10n.settings_pickImageDialogTitle,
      );
      if (bytes == null || !mounted) return; // 用户取消了
      // 先解码一张缩小的预览，让用户框选要显示的区域（比例和当前窗口一样）
      final preview = await BackgroundImageStore.decode(
        bytes,
        maxSide: AppBackgrounds.maxImageSide,
      );
      final Rect? crop;
      try {
        if (!mounted) return;
        final size = MediaQuery.sizeOf(context);
        crop = await showCropBackgroundDialog(
          context,
          image: preview,
          aspectRatio: size.width / size.height,
        );
      } finally {
        preview.dispose();
      }
      if (crop == null) return; // 在裁剪框里取消了
      await ref
          .read(backgroundImageProvider.notifier)
          .replace(bytes, crop: crop);
      await ref
          .read(appearanceProvider.notifier)
          .update((s) => s.copyWith(background: AppBackground.custom));
    } on FormatException {
      if (mounted) {
        AppToast.show(context, context.l10n.settings_imageUnreadable);
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final l10n = context.l10n;
    final mobile = t.formFactor == FormFactor.mobile;
    final s = ref.watch(appearanceProvider);
    final controller = ref.read(appearanceProvider.notifier);
    final window = ref.watch(desktopWindowProvider);
    final hasCustom = ref.watch(backgroundImageProvider).exists;
    // 选了「自己的图片」但图片不在了：显示成「无」
    final selected = s.background == AppBackground.custom && !hasCustom
        ? AppBackground.none
        : s.background;

    final backgroundPicker = Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SegmentedControl<AppBackground>(
          segments: [
            AppSegment(
              value: AppBackground.none,
              label: l10n.settings_backgroundNone,
            ),
            AppSegment(
              value: AppBackground.aurora,
              label: l10n.settings_backgroundAurora,
            ),
            AppSegment(
              value: AppBackground.dusk,
              label: l10n.settings_backgroundDusk,
            ),
            if (hasCustom)
              AppSegment(
                value: AppBackground.custom,
                label: l10n.settings_backgroundCustom,
              ),
          ],
          selected: selected,
          onChanged: (v) => controller.update((s) => s.copyWith(background: v)),
        ),
        AppButton(
          label: l10n.settings_pickImage,
          icon: AppIcons.image,
          onPressed: _picking ? null : _pickImage,
        ),
      ],
    );

    return SettingsGroup(
      title: l10n.settings_backgroundSection,
      children: [
        if (window != null)
          SettingsRow(
            label: l10n.settings_windowMaterial,
            description: l10n.settings_windowMaterialDescription,
            hint: selected == AppBackground.none
                ? null
                : l10n.settings_windowMaterialCovered,
            trailing: SegmentedControl<WindowMaterial>(
              segments: [
                AppSegment(
                  value: WindowMaterial.opaque,
                  label: l10n.settings_materialOpaque,
                ),
                AppSegment(
                  value: WindowMaterial.mica,
                  label: l10n.settings_materialMica,
                ),
                AppSegment(
                  value: WindowMaterial.acrylic,
                  label: l10n.settings_materialAcrylic,
                ),
                AppSegment(
                  value: WindowMaterial.transparent,
                  label: l10n.settings_materialTransparent,
                ),
              ],
              selected: s.windowMaterial,
              onChanged: selected == AppBackground.none
                  ? (v) =>
                        controller.update((s) => s.copyWith(windowMaterial: v))
                  : null,
            ),
          ),
        SettingsRow(
          label: l10n.settings_background,
          description: l10n.settings_backgroundDescription,
          stacked: mobile,
          trailing: backgroundPicker,
        ),
        SettingsSliderRow(
          label: l10n.settings_backgroundBlur,
          description: l10n.settings_backgroundBlurDescription,
          value: s.backgroundBlur,
          min: AppBackgrounds.minBlur,
          max: AppBackgrounds.maxBlur,
          step: 1,
          enabled: selected != AppBackground.none,
          format: (v) => '${v.round()}',
          onPreview: (v) =>
              controller.preview((s) => s.copyWith(backgroundBlur: v)),
          onCommit: (v) =>
              controller.update((s) => s.copyWith(backgroundBlur: v)),
        ),
        SettingsSliderRow(
          label: l10n.settings_transparency,
          description: l10n.settings_transparencyDescription,
          // 窗口不透明又没有背景图时，透明度不起作用，要告诉用户（DESIGN.md 7.2）
          hint: t.seeThrough
              ? null
              : window != null
              ? l10n.settings_transparencyNeedsBackdrop
              : l10n.settings_transparencyNeedsImage,
          value: s.transparency,
          min: AppColors.minTransparency,
          max: AppColors.maxTransparency,
          step: 0.05,
          format: (v) => '${(v * 100).round()}%',
          onPreview: (v) =>
              controller.preview((s) => s.copyWith(transparency: v)),
          onCommit: (v) =>
              controller.update((s) => s.copyWith(transparency: v)),
        ),
      ],
    );
  }
}
