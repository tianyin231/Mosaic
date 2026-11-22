import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/core/module/module_layout.dart';
import 'package:mosaic/core/module/module_registry.dart';
import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/settings_rows.dart';
import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/components/switch.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/controls.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';

/// 「模块」分组：每个模块一行（图标、名字、说明、开关），可以拖动排序。
///
/// - 电脑：按住左边的把手拖动；手机：长按整行拖动
/// - 读屏：每行有「上移」「下移」两个操作
/// - 核心模块（不能关的）没有开关；固定位置的模块（首页、设置）不在列表里
class ModulesSection extends ConsumerWidget {
  const ModulesSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final registry = ref.watch(moduleRegistryProvider);
    final layout = ref.watch(moduleLayoutProvider);
    final controller = ref.read(moduleLayoutProvider.notifier);

    final pinned = [
      for (final id in layout.order)
        if ((registry.byId(id)?.navPin ?? NavPin.none) != NavPin.none) id,
    ];
    final ids = [
      for (final id in layout.order)
        if (!pinned.contains(id) && registry.byId(id) != null) id,
    ];
    if (ids.isEmpty) return const SizedBox.shrink();

    Future<void> moveTo(int from, int to) async {
      if (from == to) return;
      final next = ids.toList();
      next.insert(to, next.removeAt(from));
      await controller.setOrder([...next, ...pinned]);
    }

    return SettingsGroup(
      title: context.l10n.settings_modules,
      children: [
        ReorderableList(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: ids.length,
          onReorderItem: moveTo,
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
          itemBuilder: (context, index) {
            final module = registry.byId(ids[index])!;
            return _ModuleRow(
              key: ValueKey(module.id),
              module: module,
              index: index,
              last: index == ids.length - 1,
              enabled: layout.isEnabled(module.id),
              onChanged: module.canDisable
                  ? (on) => controller.setEnabled(module.id, on)
                  : null,
              onMoveUp: index > 0 ? () => moveTo(index, index - 1) : null,
              onMoveDown: index < ids.length - 1
                  ? () => moveTo(index, index + 1)
                  : null,
            );
          },
        ),
      ],
    );
  }
}

class _ModuleRow extends StatelessWidget {
  const _ModuleRow({
    super.key,
    required this.module,
    required this.index,
    required this.last,
    required this.enabled,
    required this.onChanged,
    required this.onMoveUp,
    required this.onMoveDown,
  });

  final AppModule module;
  final int index;
  final bool last;
  final bool enabled;
  final ValueChanged<bool>? onChanged;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = t.colors;
    final mobile = t.formFactor == FormFactor.mobile;
    final title = module.title(context);
    final description = module.description(context);
    final pad = SettingsRow.paddingOf(context);

    final handle = ReorderableDragStartListener(
      index: index,
      child: MouseRegion(
        cursor: SystemMouseCursors.grab,
        child: SizedBox(
          width: AppLayout.minHitTarget(t.formFactor),
          height: AppLayout.minHitTarget(t.formFactor),
          child: Icon(
            AppIcons.dotsSixVertical,
            size: AppIconSizes.list,
            color: c.textTertiary,
          ),
        ),
      ),
    );

    Widget row = ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: mobile
            ? t.density.mobileListRow
            : ControlSizes.settingsIconRowMinHeight,
      ),
      child: Padding(
        padding: EdgeInsets.only(right: pad),
        child: Row(
          children: [
            ExcludeSemantics(child: handle),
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
            if (onChanged != null) ...[
              const SizedBox(width: AppSpacing.md),
              AppSwitch(
                value: enabled,
                semanticLabel: context.l10n.settings_moduleSwitch(title),
                onChanged: onChanged,
              ),
            ],
          ],
        ),
      ),
    );

    // 手机上长按整行就能拖
    if (mobile) {
      row = ReorderableDelayedDragStartListener(index: index, child: row);
    }

    return Semantics(
      customSemanticsActions: {
        CustomSemanticsAction(label: context.l10n.settings_moveUp): ?onMoveUp,
        CustomSemanticsAction(label: context.l10n.settings_moveDown):
            ?onMoveDown,
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 背景透明的话，拖起来时下面的行会透上来，所以行本身不画底色，由拖动时的浮层画
          row,
          if (!last)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: pad),
              child: SizedBox(height: 1, child: ColoredBox(color: c.separator)),
            ),
        ],
      ),
    );
  }
}
