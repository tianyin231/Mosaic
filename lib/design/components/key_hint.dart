import 'package:flutter/widgets.dart';

import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/spacing.dart';

/// 快捷键的小方块：「Ctrl K」「⌘,」。工具栏的搜索框、命令面板里每行右边用它（UI-8）。
///
/// 只是显示，读屏不读（快捷键由别的地方说明）。
class KeyHint extends StatelessWidget {
  const KeyHint(this.label, {super.key});

  /// 写好的快捷键，用 `AppShortcuts.label` 得到
  final String label;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = t.colors;
    return ExcludeSemantics(
      child: AppSurface(
        radius: t.radii.xs,
        color: c.bgElevated,
        strokeColor: c.separator,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xs + AppSpacing.xxs,
          vertical: AppSpacing.xxs / 2,
        ),
        child: Text(
          label,
          maxLines: 1,
          style: t.text.caption.copyWith(color: c.textSecondary),
        ),
      ),
    );
  }
}
