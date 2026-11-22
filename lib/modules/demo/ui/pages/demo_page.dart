import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/page_header.dart';
import 'package:mosaic/design/components/settings_rows.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/design/tokens/typography.dart';
import 'package:mosaic/modules/demo/domain/demo_items.dart';
import 'package:mosaic/modules/demo/ui/controllers/demo_controllers.dart';
import 'package:mosaic/modules/demo/ui/widgets/demo_page_frame.dart';

/// 示例模块的主页：计数器、最近几次初始化、示例条目（点进详情页）。
class DemoPage extends StatelessWidget {
  const DemoPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const DemoPageFrame(
      children: [
        AppPageHeader(title: '示例模块', subtitle: '把模块协议的每一项都用一次（开发用，Phase 2 删除）'),
        _CounterGroup(),
        _InitLogGroup(),
        _ItemsGroup(),
      ],
    );
  }
}

class _CounterGroup extends ConsumerWidget {
  const _CounterGroup();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final count = ref.watch(demoCounterProvider);
    final counter = ref.read(demoCounterProvider.notifier);
    return SettingsGroup(
      title: '计数器',
      children: [
        SettingsRow(
          label: '当前计数',
          description: '保存在设置里，重启后还在。也可以按 Ctrl+Shift+D，或在命令面板里搜「计数」',
          trailing: Text(
            '$count',
            style: t.text.title.copyWith(
              fontFeatures: AppTypography.tabularFigures,
            ),
          ),
        ),
        SettingsRow(
          label: '操作',
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppButton(
                label: '清零',
                onPressed: count == 0 ? null : counter.reset,
              ),
              const SizedBox(width: AppSpacing.sm),
              AppButton(
                label: '加一',
                icon: AppIcons.plus,
                variant: AppButtonVariant.primary,
                onPressed: counter.increment,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _InitLogGroup extends ConsumerWidget {
  const _InitLogGroup();

  static String _two(int n) => n.toString().padLeft(2, '0');

  static String _format(DateTime utc) {
    final t = utc.toLocal();
    return '${t.year}-${_two(t.month)}-${_two(t.day)} '
        '${_two(t.hour)}:${_two(t.minute)}:${_two(t.second)}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final log = ref.watch(demoInitLogProvider);
    const title = '最近几次初始化（记在模块的数据目录里）';
    return switch (log) {
      AsyncData(:final value) when value.isEmpty => const SettingsGroup(
        title: title,
        children: [SettingsRow(label: '还没有记录')],
      ),
      AsyncData(:final value) => SettingsGroup(
        title: title,
        children: [
          // 新的在上面
          for (final (i, time) in value.reversed.indexed)
            SettingsRow(
              label: _format(time),
              description: i == 0 ? '这一次' : null,
            ),
        ],
      ),
      AsyncError() => SettingsGroup(
        title: title,
        children: [
          SettingsRow(
            label: '读不出初始化记录',
            description: '详细错误在日志里',
            trailing: AppButton(
              label: '重试',
              onPressed: () => ref.invalidate(demoInitLogProvider),
            ),
          ),
        ],
      ),
      _ => const SettingsGroup(
        title: title,
        children: [SettingsRow(label: '正在读取…')],
      ),
    };
  }
}

class _ItemsGroup extends StatelessWidget {
  const _ItemsGroup();

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return SettingsGroup(
      title: '示例条目（也能在命令面板里搜到）',
      children: [
        for (final item in demoItems)
          SettingsRow(
            label: item.name,
            description: item.note,
            onTap: () => context.go(demoItemPath(item.id)),
            trailing: Icon(
              AppIcons.caretRight,
              size: AppIconSizes.list,
              color: t.colors.textTertiary,
            ),
          ),
      ],
    );
  }
}
