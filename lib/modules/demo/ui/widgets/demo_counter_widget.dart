import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/home_widget_card.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/typography.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/demo/ui/controllers/demo_controllers.dart';

/// 首页小组件「示例计数」：当前计数 + 「加一」按钮。
///
/// 登记时 `needsInit: true`，首页会先初始化示例模块再画它（检查首页的「加载中 / 重试」）。
class DemoCounterWidget extends ConsumerWidget {
  const DemoCounterWidget({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final count = ref.watch(demoCounterProvider);
    return HomeWidgetCard(
      title: context.l10n.demo_counterWidget,
      trailing: AppIconButton(
        icon: AppIcons.plus,
        tooltip: context.l10n.demo_increment,
        onPressed: ref.read(demoCounterProvider.notifier).increment,
      ),
      child: Text(
        '$count',
        style: t.text.largeTitle.copyWith(
          fontFeatures: AppTypography.tabularFigures,
        ),
      ),
    );
  }
}
