import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/settings_rows.dart';
import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/components/switch.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/settings/ui/widgets/plugin_row.dart';

/// 可以开关、拖动排序的插件列表。
///
/// - 电脑：按住左边的把手拖动；手机：长按整行拖（没有把手，省出地方给说明，UI-8）
/// - 读屏：每行有「上移」「下移」两个操作
/// - 核心插件（不能关的）没有开关
class PluginList extends StatelessWidget {
  const PluginList({
    super.key,
    required this.plugins,
    required this.isEnabled,
    required this.onToggle,
    required this.onReorder,
    required this.onOpen,
  });

  final List<AppModule> plugins;
  final bool Function(String id) isEnabled;
  final void Function(String id, bool enabled) onToggle;

  /// 排序变了：全部 [plugins] 的新先后
  final ValueChanged<List<String>> onReorder;

  /// 打开详情
  final ValueChanged<String> onOpen;

  void _move(int from, int to) {
    if (from == to) return;
    final ids = [for (final m in plugins) m.id];
    ids.insert(to, ids.removeAt(from));
    onReorder(ids);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return ReorderableList(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: plugins.length,
      onReorderItem: _move,
      // 行本身不画底色（半透明时会叠深），拖起来时由浮层画
      proxyDecorator: (child, index, animation) => AnimatedBuilder(
        animation: animation,
        builder: (context, child) => AppSurface(
          radius: t.radii.md,
          color: t.colors.bgElevated,
          shadows: animation.value > 0
              ? t.shadows.floating
              : const <BoxShadow>[],
          child: child!,
        ),
        child: child,
      ),
      itemBuilder: (context, index) => _row(context, index),
    );
  }

  Widget _row(BuildContext context, int index) {
    final t = context.tokens;
    final l10n = context.l10n;
    final module = plugins[index];
    final last = index == plugins.length - 1;
    final hit = AppLayout.minHitTarget(t.formFactor);
    final mobile = t.formFactor == FormFactor.mobile;

    Widget row = PluginRow(
      module: module,
      onTap: () => onOpen(module.id),
      semanticActions: {
        if (index > 0)
          CustomSemanticsAction(label: l10n.settings_moveUp): () =>
              _move(index, index - 1),
        if (!last)
          CustomSemanticsAction(label: l10n.settings_moveDown): () =>
              _move(index, index + 1),
      },
      leading: mobile
          ? null
          : ExcludeSemantics(
              child: ReorderableDragStartListener(
                index: index,
                child: MouseRegion(
                  cursor: SystemMouseCursors.grab,
                  child: SizedBox.square(
                    dimension: hit,
                    child: Icon(
                      AppIcons.dotsSixVertical,
                      size: AppIconSizes.list,
                      color: t.colors.textTertiary,
                    ),
                  ),
                ),
              ),
            ),
      trailing: module.canDisable
          ? AppSwitch(
              value: isEnabled(module.id),
              semanticLabel: l10n.settings_pluginSwitch(module.title(context)),
              onChanged: (on) => onToggle(module.id, on),
            )
          : null,
    );
    if (mobile) {
      row = ReorderableDelayedDragStartListener(index: index, child: row);
    }
    return Column(
      key: ValueKey(module.id),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        row,
        if (!last)
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: SettingsRow.paddingOf(context),
            ),
            child: SizedBox(
              height: 1,
              child: ColoredBox(color: t.colors.separator),
            ),
          ),
      ],
    );
  }
}
