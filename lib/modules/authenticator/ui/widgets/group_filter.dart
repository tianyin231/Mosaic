import 'package:flutter/widgets.dart';

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/pressable.dart';
import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/controls.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';

/// 列表上方的分组筛选（模块说明第 3 节）：「全部」、每个分组，有没填分组的条目时最后是「未分组」。
///
/// [selected] 为 null 是「全部」，空字符串是「未分组」（和 `filterByGroup` 一样）。
/// 电脑上放不下就换行；手机上一行，左右滑。没有分组时外面不放它。
class GroupFilterBar extends StatelessWidget {
  const GroupFilterBar({
    super.key,
    required this.groups,
    required this.hasUngrouped,
    required this.selected,
    required this.onSelected,
  });

  final List<String> groups;
  final bool hasUngrouped;
  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final chips = [
      _GroupChip(
        label: l10n.authenticator_allGroups,
        selected: selected == null,
        onTap: () => onSelected(null),
      ),
      for (final g in groups)
        _GroupChip(
          label: g,
          selected: selected == g,
          onTap: () => onSelected(g),
        ),
      if (hasUngrouped)
        _GroupChip(
          label: l10n.authenticator_ungrouped,
          selected: selected == '',
          onTap: () => onSelected(''),
        ),
    ];
    final label = l10n.authenticator_groupFilter;
    if (context.tokens.formFactor == FormFactor.mobile) {
      return Semantics(
        container: true,
        label: label,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final (i, chip) in chips.indexed) ...[
                if (i > 0) const SizedBox(width: AppSpacing.sm),
                chip,
              ],
            ],
          ),
        ),
      );
    }
    return Semantics(
      container: true,
      label: label,
      child: Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: chips,
      ),
    );
  }
}

/// 一个分组：选中的是强调色的浅底和字，其余是浅灰底
class _GroupChip extends StatelessWidget {
  const _GroupChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = t.colors;
    final height = ControlSizes.of(t.formFactor).segmentedHeight;
    return Pressable(
      onPressed: onTap,
      selected: selected,
      builder: (context, states) {
        final hovered = states.contains(WidgetState.hovered);
        final pressed = states.contains(WidgetState.pressed);
        final bg = selected
            ? c.accentSoft
            : pressed || hovered
            ? c.fillStrong
            : c.fill;
        return FocusRing(
          visible: states.contains(WidgetState.focused),
          radius: t.radii.sm,
          child: AnimatedSurface(
            stateKey: states.key,
            radius: t.radii.sm,
            color: bg,
            child: SizedBox(
              height: height,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: Center(
                  widthFactor: 1,
                  child: ConstrainedBox(
                    // 分组名很长时截断，不撑满一整行
                    constraints: const BoxConstraints(
                      maxWidth: ControlSizes.filterChipMaxWidth,
                    ),
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.text.callout.copyWith(
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w500,
                        color: selected ? c.accentInk : c.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
