import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Tooltip;

import 'package:mosaic/design/components/app_shape.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/motion.dart';

/// 文字提示：鼠标停一会儿（手机上长按）显示一小段说明。图标按钮、图标侧栏用它。
///
/// 读屏软件不读它（由按钮自己的 semanticLabel 负责），避免读两遍。
class AppTooltip extends StatelessWidget {
  const AppTooltip({super.key, required this.message, required this.child});

  final String message;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Tooltip(
      message: message,
      waitDuration: AppMotion.tooltipDelay,
      excludeFromSemantics: true,
      decoration: ShapeDecoration(
        color: t.colors.bgElevated,
        shape: AppShape.border(
          t.radii.sm,
          side: BorderSide(color: t.colors.separator),
        ),
        shadows: t.shadows.floating,
      ),
      textStyle: t.text.caption.copyWith(color: t.colors.textPrimary),
      child: child,
    );
  }
}
