import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/settings_rows.dart';
import 'package:mosaic/design/components/switch.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/demo/ui/controllers/demo_controllers.dart';

/// 设置页里的「示例」分区。
///
/// 打开设置页不会初始化模块，所以这里只读写设置（计数、故意失败的开关），不碰数据目录。
class DemoSettingsSection extends ConsumerWidget {
  const DemoSettingsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final failInit = ref.watch(demoFailInitProvider);
    final count = ref.watch(demoCounterProvider);
    return SettingsGroup(
      title: l10n.demo_title,
      children: [
        SettingsRow(
          label: l10n.demo_failInit,
          description: l10n.demo_failInitDescription,
          trailing: AppSwitch(
            value: failInit,
            semanticLabel: l10n.demo_failInit,
            onChanged: ref.read(demoFailInitProvider.notifier).set,
          ),
        ),
        SettingsRow(
          label: l10n.demo_resetCount,
          description: l10n.demo_countNow(count),
          trailing: AppButton(
            label: l10n.demo_reset,
            variant: AppButtonVariant.destructive,
            onPressed: count == 0
                ? null
                : ref.read(demoCounterProvider.notifier).reset,
          ),
        ),
      ],
    );
  }
}
