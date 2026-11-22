import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/core/module/module_context.dart';
import 'package:mosaic/design/components/toast.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/demo/data/demo_init_log.dart';
import 'package:mosaic/modules/demo/domain/demo_items.dart';
import 'package:mosaic/modules/demo/ui/controllers/demo_controllers.dart';
import 'package:mosaic/modules/demo/ui/demo_shortcuts.dart';
import 'package:mosaic/modules/demo/spike/spike_audio_handler.dart';
import 'package:mosaic/modules/demo/ui/pages/audio_spike_page.dart';
import 'package:mosaic/modules/demo/ui/pages/demo_item_page.dart';
import 'package:mosaic/modules/demo/ui/pages/demo_page.dart';
import 'package:mosaic/modules/demo/ui/widgets/demo_counter_widget.dart';
import 'package:mosaic/modules/demo/ui/widgets/demo_settings_section.dart';

/// 示例模块（docs/modules/demo.md）：把模块协议的每一项都用一次，给以后写真正的模块当样板。
///
/// **临时模块**：只在调试版里登记，Phase 2 开始后删除。
class DemoModule extends AppModule {
  const DemoModule();

  @override
  String get id => demoModuleId;

  @override
  String title(BuildContext context) => context.l10n.demo_title;

  @override
  String? description(BuildContext context) => context.l10n.demo_description;

  @override
  IconData get icon => AppIcons.star;

  @override
  IconData get selectedIcon => AppIcons.starFill;

  /// P2-1 技术验证（spike 分支）：启动时初始化播放器和系统媒体控制
  static Future<void> initAudioSpike() => initAudioSpikeImpl();

  @override
  List<RouteBase> get routes => [
    GoRoute(
      path: '/demo',
      builder: (context, state) => const DemoPage(),
      routes: [
        // P2-1 技术验证（spike 分支）
        GoRoute(
          path: 'audio',
          builder: (context, state) => const AudioSpikePage(),
        ),
        GoRoute(
          path: 'item/:itemId',
          builder: (context, state) =>
              DemoItemPage(itemId: state.pathParameters['itemId']!),
        ),
      ],
    ),
  ];

  @override
  Widget? buildSettingsSection(BuildContext context) =>
      const DemoSettingsSection();

  @override
  List<HomeWidgetSpec> homeWidgets(BuildContext context) => [
    HomeWidgetSpec(
      id: 'counter',
      title: context.l10n.demo_counterWidget,
      builder: (context) => const DemoCounterWidget(),
    ),
  ];

  @override
  List<AppCommand> commands(BuildContext context) => [
    AppCommand(
      id: 'increment',
      title: context.l10n.demo_incrementCommand,
      icon: AppIcons.plus,
      keywords: [
        'demo',
        'count',
        ...context.l10n.demo_commandKeywords.split(' '),
      ],
      shortcut: DemoShortcuts.increment,
      run: (context) async {
        final container = ProviderScope.containerOf(context);
        await container.read(demoCounterProvider.notifier).increment();
        if (context.mounted) {
          AppToast.show(
            context,
            context.l10n.demo_countToast(container.read(demoCounterProvider)),
            icon: AppIcons.plus,
          );
        }
      },
    ),
  ];

  @override
  bool get searchable => true;

  @override
  Future<List<SearchResult>> search(String query) async => [
    for (final item in searchDemoItems(query))
      SearchResult(
        title: item.name,
        subtitle: item.note,
        icon: AppIcons.star,
        open: (context) => context.go(demoItemPath(item.id)),
      ),
  ];

  @override
  Future<void> init(ModuleContext context) async {
    if (context.settings.getBool(DemoSettingKeys.failInit) ?? false) {
      // 故意失败：检查外壳的「重试」页面（设置里的开关）
      throw StateError('示例模块：设置里打开了「初始化时故意失败」');
    }
    await DemoInitLog(context.dataDir).record(DateTime.now());
    context.log.info('初始化完成');
  }

  @override
  Future<void> dispose() async {
    // 示例模块没有要释放的东西；真正的模块在这里关数据库、停后台任务
  }
}
