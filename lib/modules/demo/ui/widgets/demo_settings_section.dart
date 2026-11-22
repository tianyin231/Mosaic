import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/settings_rows.dart';
import 'package:mosaic/design/components/switch.dart';
import 'package:mosaic/modules/demo/ui/controllers/demo_controllers.dart';

/// 设置页里的「示例」分区。
///
/// 打开设置页不会初始化模块，所以这里只读写设置（计数、故意失败的开关），不碰数据目录。
class DemoSettingsSection extends ConsumerWidget {
  const DemoSettingsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final failInit = ref.watch(demoFailInitProvider);
    final count = ref.watch(demoCounterProvider);
    return SettingsGroup(
      title: '示例',
      children: [
        SettingsRow(
          label: '初始化时故意失败',
          description: '下次初始化时生效（在上面把「示例」关掉再打开，或重启 App），用来检查「重试」页面',
          trailing: AppSwitch(
            value: failInit,
            semanticLabel: '初始化时故意失败',
            onChanged: ref.read(demoFailInitProvider.notifier).set,
          ),
        ),
        SettingsRow(
          label: '计数清零',
          description: '现在是 $count',
          trailing: AppButton(
            label: '清零',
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
