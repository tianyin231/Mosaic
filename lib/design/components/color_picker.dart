import 'package:flutter/widgets.dart';

import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/components/text_field.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/controls.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';

/// 取色器：上面是「饱和度 / 亮度」方块，中间是色相条，下面是十六进制输入框。
///
/// 内部按 HSV 记颜色，所以把颜色拖到灰色（饱和度 0）时色相不会丢。
/// 每次变化都调用 [onChanged]（颜色都是不透明的）。
class AppColorPicker extends StatefulWidget {
  const AppColorPicker({
    super.key,
    required this.color,
    required this.onChanged,
  });

  final Color color;
  final ValueChanged<Color> onChanged;

  /// `#RRGGBB` 或 `RRGGBB`（大小写都行）→ 颜色；格式不对返回 null
  static Color? parseHex(String text) {
    final m = RegExp(r'^#?([0-9a-fA-F]{6})$').firstMatch(text.trim());
    if (m == null) return null;
    return Color(0xFF000000 | int.parse(m.group(1)!, radix: 16));
  }

  /// 颜色 → `#RRGGBB`（大写）
  static String toHex(Color color) =>
      '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

  @override
  State<AppColorPicker> createState() => _AppColorPickerState();
}

class _AppColorPickerState extends State<AppColorPicker> {
  late HSVColor _hsv = HSVColor.fromColor(widget.color);
  late final TextEditingController _hex = TextEditingController(
    text: AppColorPicker.toHex(widget.color),
  );

  @override
  void didUpdateWidget(AppColorPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 外面改了颜色（不是自己拖出来的）才同步，免得色相跳动
    if (widget.color.toARGB32() != _hsv.toColor().toARGB32()) {
      _hsv = HSVColor.fromColor(widget.color);
      _hex.text = AppColorPicker.toHex(widget.color);
    }
  }

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  void _set(HSVColor hsv, {bool updateText = true}) {
    setState(() => _hsv = hsv);
    final color = hsv.toColor();
    if (updateText) _hex.text = AppColorPicker.toHex(color);
    widget.onChanged(color);
  }

  void _onHexChanged(String text) {
    final color = AppColorPicker.parseHex(text);
    if (color != null) _set(HSVColor.fromColor(color), updateText: false);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final sizes = ControlSizes.of(t.formFactor);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: sizes.colorPlaneHeight,
          child: _SaturationValuePlane(hsv: _hsv, onChanged: _set),
        ),
        const SizedBox(height: AppSpacing.md),
        SizedBox(
          height: sizes.sliderHeight,
          child: _HueBar(
            hue: _hsv.hue,
            onChanged: (h) => _set(_hsv.withHue(h)),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          controller: _hex,
          placeholder: '#RRGGBB',
          onChanged: _onHexChanged,
          onSubmitted: _onHexChanged,
        ),
      ],
    );
  }
}

/// 饱和度（横向）× 亮度（纵向）方块
class _SaturationValuePlane extends StatelessWidget {
  const _SaturationValuePlane({required this.hsv, required this.onChanged});

  final HSVColor hsv;
  final ValueChanged<HSVColor> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final hueColor = HSVColor.fromAHSV(1, hsv.hue, 1, 1).toColor();
    return LayoutBuilder(
      builder: (context, c) {
        void pick(Offset p) => onChanged(
          hsv
              .withSaturation((p.dx / c.maxWidth).clamp(0.0, 1.0))
              .withValue(1 - (p.dy / c.maxHeight).clamp(0.0, 1.0)),
        );
        const step = 0.05;
        String pct(double v) => '${(v.clamp(0.0, 1.0) * 100).round()}%';
        return Semantics(
          slider: true,
          label: context.l10n.design_saturation,
          value: pct(hsv.saturation),
          increasedValue: pct(hsv.saturation + step),
          decreasedValue: pct(hsv.saturation - step),
          onIncrease: () => onChanged(
            hsv.withSaturation((hsv.saturation + step).clamp(0, 1)),
          ),
          onDecrease: () => onChanged(
            hsv.withSaturation((hsv.saturation - step).clamp(0, 1)),
          ),
          child: GestureDetector(
            excludeFromSemantics: true,
            onPanDown: (d) => pick(d.localPosition),
            onPanUpdate: (d) => pick(d.localPosition),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: AppSurface(
                    radius: t.radii.md,
                    strokeColor: t.colors.cardStroke,
                    clipContent: true,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [const Color(0xFFFFFFFF), hueColor],
                        ),
                      ),
                      child: const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0x00000000), Color(0xFF000000)],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: hsv.saturation * c.maxWidth,
                  top: (1 - hsv.value) * c.maxHeight,
                  child: FractionalTranslation(
                    translation: const Offset(-0.5, -0.5),
                    child: _Thumb(color: hsv.toColor()),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// 色相条（0–360°）
class _HueBar extends StatelessWidget {
  const _HueBar({required this.hue, required this.onChanged});

  final double hue;
  final ValueChanged<double> onChanged;

  static final List<Color> _rainbow = [
    for (var h = 0; h <= 360; h += 60)
      HSVColor.fromAHSV(1, h.toDouble() % 360, 1, 1).toColor(),
  ];

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final knob = ControlSizes.of(t.formFactor).sliderKnob;
    return LayoutBuilder(
      builder: (context, c) {
        final travel = (c.maxWidth - knob).clamp(1.0, double.infinity);
        void pick(Offset p) =>
            onChanged(((p.dx - knob / 2) / travel).clamp(0.0, 1.0) * 360);
        const step = 10.0;
        return Semantics(
          slider: true,
          label: context.l10n.design_hue,
          value: '${hue.round()}°',
          increasedValue: '${(hue + step).clamp(0, 360).round()}°',
          decreasedValue: '${(hue - step).clamp(0, 360).round()}°',
          onIncrease: () => onChanged((hue + step).clamp(0, 360)),
          onDecrease: () => onChanged((hue - step).clamp(0, 360)),
          child: GestureDetector(
            excludeFromSemantics: true,
            behavior: HitTestBehavior.opaque,
            onHorizontalDragDown: (d) => pick(d.localPosition),
            onHorizontalDragUpdate: (d) => pick(d.localPosition),
            onTapUp: (d) => pick(d.localPosition),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: knob / 2,
                  right: knob / 2,
                  top: (c.maxHeight - ControlSizes.hueTrack) / 2,
                  height: ControlSizes.hueTrack,
                  child: AppSurface(
                    radius: ControlSizes.hueTrack / 2,
                    strokeColor: t.colors.cardStroke,
                    clipContent: true,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: _rainbow),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: hue / 360 * travel,
                  top: (c.maxHeight - knob) / 2,
                  child: _Thumb(
                    color: HSVColor.fromAHSV(1, hue, 1, 1).toColor(),
                    size: knob,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// 白色圆环 + 当前颜色
class _Thumb extends StatelessWidget {
  const _Thumb({required this.color, this.size});

  final Color color;
  final double? size;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final d = size ?? ControlSizes.of(t.formFactor).sliderKnob;
    return IgnorePointer(
      child: AppSurface(
        radius: d / 2,
        color: t.colors.knob,
        shadows: t.shadows.knob,
        child: Padding(
          padding: const EdgeInsets.all(ControlSizes.inset + 1),
          child: AppSurface(
            radius: d / 2,
            color: color,
            child: SizedBox.square(dimension: d - (ControlSizes.inset + 1) * 2),
          ),
        ),
      ),
    );
  }
}
