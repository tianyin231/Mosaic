import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/dev/gallery_sections.dart';
import 'package:mosaic/design/components/color_swatch.dart';
import 'package:mosaic/design/components/page_header.dart';
import 'package:mosaic/design/components/slider.dart';
import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/accent_presets.dart';
import 'package:mosaic/design/tokens/controls.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';

/// 组件预览页（开发用）：把所有基础组件摆出来，方便在真机上检查效果。
///
/// 只在调试版里登记（main.dart → devToolsProvider），从设置「关于」里打开。
/// 外观在设置里改，所有组件会跟着变。
class GalleryPage extends StatelessWidget {
  const GalleryPage({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    // 不画底色：内容区底色由外壳统一画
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
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppPageHeader(
                    title: '组件预览',
                    subtitle: 'Mosaic 的基础组件。在设置里改外观，所有组件会跟着变。',
                  ),
                  SizedBox(height: AppSpacing.xl),
                  GallerySection(title: '滑块和色块', child: _SliderAndSwatches()),
                  GallerySections(),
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

/// 滑块、颜色色块（P1-7 新加的组件）。
class _SliderAndSwatches extends StatefulWidget {
  const _SliderAndSwatches();

  @override
  State<_SliderAndSwatches> createState() => _SliderAndSwatchesState();
}

class _SliderAndSwatchesState extends State<_SliderAndSwatches> {
  double _value = 40;
  Color _color = AccentPreset.blue.color;

  @override
  Widget build(BuildContext context) {
    final sizes = ControlSizes.of(context.tokens.formFactor);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GalleryRow(
          label: '滑块（步长 5）：${_value.round()}',
          child: SizedBox(
            width: ControlSizes.sliderWidth,
            child: AppSlider(
              value: _value,
              max: 100,
              step: 5,
              semanticLabel: '示例滑块',
              onChanged: (v) => setState(() => _value = v),
            ),
          ),
        ),
        const GalleryRow(
          label: '禁用',
          child: SizedBox(
            width: ControlSizes.sliderWidth,
            child: AppSlider(value: 0.3, onChanged: null),
          ),
        ),
        GalleryRow(
          label: '颜色色块',
          child: Wrap(
            spacing: sizes.swatchGap,
            children: [
              for (final preset in AccentPreset.values)
                AppColorSwatch(
                  color: preset.color,
                  semanticLabel: preset.name,
                  selected: _color == preset.color,
                  onTap: () => setState(() => _color = preset.color),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
