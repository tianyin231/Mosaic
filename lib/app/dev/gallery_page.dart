import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/dev/gallery_sections.dart';
import 'package:mosaic/core/platform/window/desktop_window.dart';
import 'package:mosaic/design/components/pressable.dart';
import 'package:mosaic/design/components/segmented_control.dart';
import 'package:mosaic/design/components/slider.dart';
import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/theme/appearance.dart';
import 'package:mosaic/design/tokens/accent_presets.dart';
import 'package:mosaic/design/tokens/controls.dart';
import 'package:mosaic/design/tokens/glass.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';

/// 组件预览页（临时）：把所有基础组件摆出来，方便在真机上检查效果。
///
/// P1-5 做好外壳、P1-8 做好首页之后，改成从设置或命令面板里打开的调试页面。
class GalleryPage extends StatelessWidget {
  const GalleryPage({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    // 不画底色：页面底色由页面切换动画统一画（page_transitions.dart）
    return SafeArea(
      child: ListView(
        padding: EdgeInsets.symmetric(
          horizontal: AppLayout.pageInset(t.formFactor),
          vertical: AppSpacing.xl,
        ),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppLayout.readableMaxWidth,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('组件预览', style: t.text.largeTitle),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Mosaic 的基础组件。改下面的外观设置，所有组件会跟着变。',
                    style: t.text.callout.copyWith(
                      color: t.colors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  const GallerySection(
                    title: '外观',
                    child: _AppearanceControls(),
                  ),
                  const GallerySections(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 一个带标题的卡片区块。
class GallerySection extends StatelessWidget {
  const GallerySection({super.key, required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: t.text.headline),
          const SizedBox(height: AppSpacing.sm),
          AppSurface(
            radius: t.radii.lg,
            color: t.colors.card,
            strokeColor: t.colors.cardStroke,
            shadows: t.shadows.card,
            padding: EdgeInsets.all(t.density.cardPadding),
            child: child,
          ),
        ],
      ),
    );
  }
}

/// 一行「标签 + 控件」，窄屏上会自动换行。
class GalleryRow extends StatelessWidget {
  const GalleryRow({super.key, required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: t.text.caption.copyWith(color: t.colors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.xs),
          child,
        ],
      ),
    );
  }
}

class _AppearanceControls extends ConsumerWidget {
  const _AppearanceControls();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(appearanceProvider);
    void update(AppearanceSettings Function(AppearanceSettings) change) =>
        ref.read(appearanceProvider.notifier).update(change);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GalleryRow(
          label: '外观模式',
          child: SegmentedControl<ThemeMode>(
            segments: const [
              AppSegment(value: ThemeMode.light, label: '浅色'),
              AppSegment(value: ThemeMode.dark, label: '深色'),
              AppSegment(value: ThemeMode.system, label: '跟随系统'),
            ],
            selected: s.themeMode,
            onChanged: (v) => update((s) => s.copyWith(themeMode: v)),
          ),
        ),
        GalleryRow(
          label: '强调色',
          child: Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final preset in AccentPreset.values)
                _Swatch(
                  color: preset.color,
                  label: preset.name,
                  selected: s.accent == preset.color,
                  onTap: () => update((s) => s.copyWith(accent: preset.color)),
                ),
            ],
          ),
        ),
        GalleryRow(
          label: '界面密度',
          child: SegmentedControl<UiDensity>(
            segments: const [
              AppSegment(value: UiDensity.comfortable, label: '舒适'),
              AppSegment(value: UiDensity.compact, label: '紧凑'),
            ],
            selected: s.density,
            onChanged: (v) => update((s) => s.copyWith(density: v)),
          ),
        ),
        GalleryRow(
          label: '圆角大小',
          child: SegmentedControl<double>(
            segments: const [
              AppSegment(value: 0.6, label: '小'),
              AppSegment(value: 1.0, label: '标准'),
              AppSegment(value: 1.4, label: '大'),
            ],
            selected: s.cornerScale,
            onChanged: (v) => update((s) => s.copyWith(cornerScale: v)),
          ),
        ),
        GalleryRow(
          label: '浮层毛玻璃（滑块：拖动时 preview，松手 update 保存）',
          child: SizedBox(
            width: ControlSizes.sliderWidth,
            child: AppSlider(
              value: s.glassStrength,
              min: AppGlass.minStrength,
              max: AppGlass.maxStrength,
              step: 1,
              semanticLabel: '浮层毛玻璃',
              onChanged: (v) => ref
                  .read(appearanceProvider.notifier)
                  .preview((s) => s.copyWith(glassStrength: v)),
              onChangeEnd: (v) => update((s) => s.copyWith(glassStrength: v)),
            ),
          ),
        ),
        // 窗口相关的设置只在电脑上有
        if (ref.watch(desktopWindowProvider) != null) ...[
          GalleryRow(
            label: '窗口材质（不支持的系统会自动退回不透明）',
            child: SegmentedControl<WindowMaterial>(
              segments: const [
                AppSegment(value: WindowMaterial.opaque, label: '不透明'),
                AppSegment(value: WindowMaterial.mica, label: '云母'),
                AppSegment(value: WindowMaterial.acrylic, label: '亚克力'),
                AppSegment(value: WindowMaterial.transparent, label: '透明'),
              ],
              selected: s.windowMaterial,
              onChanged: (v) => update((s) => s.copyWith(windowMaterial: v)),
            ),
          ),
          GalleryRow(
            label: '窗口按钮',
            child: SegmentedControl<WindowControlsStyle>(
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
      ],
    );
  }
}

/// 强调色色块，选中时外面有一圈同色的框。
class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.color,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final Color color;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    const size = AppSpacing.xl;
    return Pressable(
      onPressed: onTap,
      selected: selected,
      semanticLabel: '强调色 $label',
      builder: (context, states) => Padding(
        padding: const EdgeInsets.all(AppSpacing.xs),
        child: FocusRing(
          visible: selected || states.contains(WidgetState.focused),
          radius: size / 2,
          child: AppSurface(
            radius: size / 2,
            color: color,
            strokeColor: t.colors.cardStroke,
            child: const SizedBox.square(dimension: size),
          ),
        ),
      ),
    );
  }
}
