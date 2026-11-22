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
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/core/platform/shortcuts.dart';
import 'package:mosaic/modules/demo/domain/demo_items.dart';
import 'package:mosaic/modules/demo/ui/demo_shortcuts.dart';
import 'package:mosaic/modules/demo/ui/controllers/demo_controllers.dart';
import 'package:mosaic/modules/demo/ui/widgets/demo_page_frame.dart';

/// 示例模块的主页：计数器、最近几次初始化、示例条目（点进详情页）。
class DemoPage extends StatelessWidget {
  const DemoPage({super.key});

  @override
  Widget build(BuildContext context) {
    return DemoPageFrame(
      children: [
        AppPageHeader(
          title: context.l10n.demo_pageTitle,
          subtitle: context.l10n.demo_pageSubtitle,
        ),
        const _CounterGroup(),
        const _InitLogGroup(),
        const _ItemsGroup(),
        // P2-1 技术验证（spike 分支）
        SettingsGroup(
          title: 'P2-1 技术验证',
          children: [
            SettingsRow(
              label: '音频技术验证',
              description: '对比 media_kit 和 just_audio，读标签和封面',
              onTap: () => context.go('/demo/audio'),
            ),
          ],
        ),
      ],
    );
  }
}

class _CounterGroup extends ConsumerWidget {
  const _CounterGroup();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final l10n = context.l10n;
    final count = ref.watch(demoCounterProvider);
    final counter = ref.read(demoCounterProvider.notifier);
    return SettingsGroup(
      title: l10n.demo_counter,
      children: [
        SettingsRow(
          label: l10n.demo_currentCount,
          description: l10n.demo_currentCountDescription(
            AppShortcuts.label(DemoShortcuts.increment),
          ),
          trailing: Text(
            '$count',
            style: t.text.title.copyWith(
              fontFeatures: AppTypography.tabularFigures,
            ),
          ),
        ),
        SettingsRow(
          label: l10n.demo_actions,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppButton(
                label: l10n.demo_reset,
                onPressed: count == 0 ? null : counter.reset,
              ),
              const SizedBox(width: AppSpacing.sm),
              AppButton(
                label: l10n.demo_increment,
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
    final l10n = context.l10n;
    final log = ref.watch(demoInitLogProvider);
    final title = l10n.demo_initLog;
    return switch (log) {
      AsyncData(:final value) when value.isEmpty => SettingsGroup(
        title: title,
        children: [SettingsRow(label: l10n.demo_initLogEmpty)],
      ),
      AsyncData(:final value) => SettingsGroup(
        title: title,
        children: [
          // 新的在上面
          for (final (i, time) in value.reversed.indexed)
            SettingsRow(
              label: _format(time),
              description: i == 0 ? l10n.demo_initLogThisTime : null,
            ),
        ],
      ),
      AsyncError() => SettingsGroup(
        title: title,
        children: [
          SettingsRow(
            label: l10n.demo_initLogFailed,
            description: l10n.demo_seeLog,
            trailing: AppButton(
              label: l10n.common_retry,
              onPressed: () => ref.invalidate(demoInitLogProvider),
            ),
          ),
        ],
      ),
      _ => SettingsGroup(
        title: title,
        children: [SettingsRow(label: l10n.common_reading)],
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
      title: context.l10n.demo_items,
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
