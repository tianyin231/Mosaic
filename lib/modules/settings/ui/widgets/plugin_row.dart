import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/pressable.dart';
import 'package:mosaic/design/components/settings_rows.dart';
import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/controls.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';

/// 插件管理页的一行：图标、名字、一句话说明和「›」，点了看详情；右边可以再放开关或按钮。
///
/// 只有中间这一块能点，左边的拖动把手和右边的控件不算，免得点开关时整行跟着变色。
class PluginRow extends StatelessWidget {
  const PluginRow({
    super.key,
    required this.module,
    required this.onTap,
    this.leading,
    this.trailing,
    this.semanticActions = const {},
  });

  final AppModule module;
  final VoidCallback onTap;

  /// 左边的拖动把手
  final Widget? leading;

  /// 右边的开关或按钮
  final Widget? trailing;

  /// 读屏的额外操作（上移、下移）
  final Map<CustomSemanticsAction, VoidCallback> semanticActions;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = t.colors;
    final mobile = t.formFactor == FormFactor.mobile;
    final pad = SettingsRow.paddingOf(context);
    final description = module.description(context);

    final content = ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: mobile
            ? t.density.mobileListRow
            : ControlSizes.settingsIconRowMinHeight,
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          leading == null ? pad : 0,
          AppSpacing.sm,
          trailing == null ? pad : AppSpacing.sm,
          AppSpacing.sm,
        ),
        child: Row(
          children: [
            AppSurface(
              radius: t.radii.sm,
              color: c.accentSoft,
              child: SizedBox.square(
                dimension: ControlSizes.iconBadge,
                child: Icon(
                  module.icon,
                  size: AppIconSizes.list,
                  color: c.accentInk,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    module.title(context),
                    style: mobile
                        ? t.text.body
                        : t.text.callout.copyWith(fontWeight: FontWeight.w500),
                  ),
                  if (description != null)
                    Text(
                      description,
                      style: t.text.caption.copyWith(
                        fontWeight: FontWeight.w400,
                        color: c.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Icon(
              AppIcons.caretRight,
              size: AppIconSizes.list,
              color: c.textTertiary,
            ),
          ],
        ),
      ),
    );

    return Row(
      children: [
        ?leading,
        Expanded(
          child: Pressable(
            onPressed: onTap,
            pressScale: null,
            builder: (context, states) => FocusRing(
              visible: states.contains(WidgetState.focused),
              radius: t.radii.sm,
              child: AnimatedSurface(
                stateKey: states.key,
                radius: t.radii.sm,
                color: states.contains(WidgetState.pressed)
                    ? c.fillStrong
                    : states.contains(WidgetState.hovered)
                    ? c.fill
                    : const Color(0x00000000),
                child: Semantics(
                  customSemanticsActions: semanticActions.isEmpty
                      ? null
                      : semanticActions,
                  child: content,
                ),
              ),
            ),
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: AppSpacing.sm),
          trailing!,
          SizedBox(width: pad),
        ],
      ],
    );
  }
}
