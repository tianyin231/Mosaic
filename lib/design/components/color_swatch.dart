import 'package:flutter/widgets.dart';

import 'package:mosaic/design/components/pressable.dart';
import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/controls.dart';
import 'package:mosaic/design/tokens/layout.dart';

/// 圆形颜色色块（选强调色用）。选中时外面有一圈强调色的框。
///
/// 直径：电脑 20，手机 26；手机上能点到的范围补足到 44 × 44。
/// [child] 可以在色块上放一个图标（比如「自定义颜色」的 +）。
class AppColorSwatch extends StatelessWidget {
  const AppColorSwatch({
    super.key,
    required this.color,
    required this.semanticLabel,
    required this.selected,
    required this.onTap,
    this.child,
  });

  final Color color;
  final String semanticLabel;
  final bool selected;
  final VoidCallback? onTap;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final size = ControlSizes.of(t.formFactor).swatch;
    final hit = AppLayout.minHitTarget(t.formFactor);
    return Pressable(
      onPressed: onTap,
      selected: selected,
      semanticLabel: semanticLabel,
      builder: (context, states) => SizedBox.square(
        dimension: hit > size ? hit : size,
        child: Center(
          child: FocusRing(
            visible: selected || states.contains(WidgetState.focused),
            radius: size / 2,
            child: AppSurface(
              radius: size / 2,
              color: color,
              strokeColor: t.colors.cardStroke,
              child: SizedBox.square(
                dimension: size,
                child: child == null ? null : Center(child: child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
