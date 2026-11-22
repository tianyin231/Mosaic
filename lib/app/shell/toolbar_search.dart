import 'package:material_ui/material_ui.dart';

import 'package:mosaic/core/module/command_palette_intent.dart';
import 'package:mosaic/core/platform/shortcuts.dart';
import 'package:mosaic/design/components/pressable.dart';
import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/controls.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';

/// 电脑工具栏中间的搜索框（原型）：看起来像输入框，点一下打开命令面板。右边标着快捷键。
class ToolbarSearch extends StatelessWidget {
  const ToolbarSearch({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = t.colors;
    final height = ControlSizes.of(t.formFactor).fieldHeight;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: AppLayout.toolbarSearchWidth),
      child: Pressable(
        onPressed: () =>
            Actions.invoke(context, const OpenCommandPaletteIntent()),
        pressScale: null,
        semanticLabel: context.l10n.shell_searchOrCommand,
        builder: (context, states) => FocusRing(
          visible: states.contains(WidgetState.focused),
          radius: t.radii.sm,
          child: AnimatedSurface(
            stateKey: states.key,
            radius: t.radii.sm,
            color: states.contains(WidgetState.hovered) ? c.fillStrong : c.fill,
            child: SizedBox(
              height: height,
              child: Padding(
                padding: const EdgeInsets.only(
                  left: AppSpacing.md,
                  right: AppSpacing.xs,
                ),
                child: ExcludeSemantics(
                  child: Row(
                    children: [
                      Icon(
                        AppIcons.magnifyingGlass,
                        size: AppIconSizes.list,
                        color: c.textSecondary,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          context.l10n.shell_searchHint,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.text.callout.copyWith(
                            color: c.textSecondary,
                          ),
                        ),
                      ),
                      AppSurface(
                        radius: t.radii.xs,
                        color: c.bgElevated,
                        strokeColor: c.separator,
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.xs + AppSpacing.xxs,
                          vertical: AppSpacing.xxs / 2,
                        ),
                        child: Text(
                          AppShortcuts.label(AppShortcuts.commandPalette),
                          style: t.text.caption.copyWith(
                            color: c.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
