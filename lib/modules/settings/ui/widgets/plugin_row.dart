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

/// 插件管理页的一行：图标、名字、一句话说明，右边可以放开关或按钮，最右边是「›」。点了看详情。
///
/// 「›」永远在最右边，几组之间上下对齐（UI-8；和 Windows 11 设置里带开关的行一样）。
/// 整行都能点，但左边的拖动把手和右边的开关、按钮自己管自己：点它们不会打开详情，
/// 指着它们时整行也不变色（底色画在下面一层，控件叠在上面）。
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

  /// 左边的拖动把手（只有电脑上有）
  final Widget? leading;

  /// 右边的开关或按钮，在「›」左边
  final Widget? trailing;

  /// 读屏的额外操作（上移、下移）
  final Map<CustomSemanticsAction, VoidCallback> semanticActions;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = t.colors;
    final mobile = t.formFactor == FormFactor.mobile;
    final pad = SettingsRow.paddingOf(context);
    final title = module.title(context);
    final description = module.description(context);

    // 下面一层：整行的底色、焦点框，点了打开详情。读屏念名字和说明
    final background = Pressable(
      onPressed: onTap,
      pressScale: null,
      semanticLabel: description == null ? title : '$title\n$description',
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
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );

    // 上面一层：只有开关、按钮接收点击，其余的点下去落到底下那层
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
          pad,
          AppSpacing.sm,
        ),
        child: Row(
          children: [
            Expanded(
              child: IgnorePointer(
                child: ExcludeSemantics(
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
                              title,
                              style: mobile
                                  ? t.text.body
                                  : t.text.callout.copyWith(
                                      fontWeight: FontWeight.w500,
                                    ),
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
                    ],
                  ),
                ),
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: AppSpacing.sm),
              trailing!,
            ],
            const SizedBox(width: AppSpacing.sm),
            IgnorePointer(
              child: Icon(
                AppIcons.caretRight,
                size: AppIconSizes.list,
                color: c.textTertiary,
              ),
            ),
          ],
        ),
      ),
    );

    return Row(
      children: [
        ?leading,
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(child: background),
              content,
            ],
          ),
        ),
      ],
    );
  }
}
