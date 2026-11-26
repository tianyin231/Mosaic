import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rfw/rfw.dart';

import 'package:mosaic/app/plugins/plugin_instance.dart';
import 'package:mosaic/app/plugins/plugin_store.dart';
import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/core/module/module_context.dart';
import 'package:mosaic/core/module/module_providers.dart';
import 'package:mosaic/design/components/home_widget_card.dart';
import 'package:mosaic/design/components/toast.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/spacing.dart';

/// 把一个插件包装成普通模块（插件验证 spike）：和内置模块一样进导航、首页、命令面板、模块管理。
///
/// 插件的界面和脚本在模块初始化时才加载（懒初始化，和内置模块一样）
class PluginModule extends AppModule {
  PluginModule(this.plugin);

  final InstalledPlugin plugin;
  final _Box _box = _Box();

  PluginInstance? get instance => _box.instance;

  @override
  String get id => plugin.manifest.id;

  @override
  String title(BuildContext context) => plugin.manifest.name;

  @override
  String? description(BuildContext context) => plugin.manifest.description;

  @override
  IconData get icon => pluginIcon(plugin.manifest.icon);

  @override
  List<RouteBase> get routes => [
    if (plugin.manifest.page)
      GoRoute(
        path: '/$id',
        builder: (context, state) =>
            PluginView(module: this, widget: 'Page', fill: true),
      ),
  ];

  @override
  List<HomeWidgetSpec> homeWidgets(BuildContext context) {
    final hw = plugin.manifest.homeWidget;
    if (hw == null) return const [];
    return [
      HomeWidgetSpec(
        id: 'main',
        title: hw.title,
        size: hw.wide ? HomeWidgetSize.wide : HomeWidgetSize.small,
        builder: (context) => HomeWidgetCard(
          title: hw.title,
          child: PluginView(module: this, widget: 'HomeWidget'),
        ),
      ),
    ];
  }

  @override
  List<AppCommand> commands(BuildContext context) => [
    for (final c in plugin.manifest.commands)
      AppCommand(
        id: c.id,
        title: c.title,
        icon: icon,
        keywords: c.keywords,
        run: (ctx) => unawaited(_runCommand(ctx, c.id)),
      ),
  ];

  Future<void> _runCommand(BuildContext context, String commandId) async {
    await ProviderScope.containerOf(
      context,
      listen: false,
    ).read(moduleRuntimeProvider).ensureInitialized(id);
    final inst = instance;
    if (inst == null || !context.mounted) return;
    inst.toastSink ??= (m) => AppToast.show(context, m);
    inst.runCommand(commandId);
  }

  @override
  Future<void> init(ModuleContext context) async {
    final inst = PluginInstance(plugin, settings: context.settings);
    await inst.start();
    _box.instance = inst;
  }

  @override
  Future<void> dispose() async {
    _box.instance?.dispose();
    _box.instance = null;
  }
}

class _Box {
  PluginInstance? instance;
}

IconData pluginIcon(String name) => switch (name) {
  'plus' => AppIcons.plus,
  'pencil' => AppIcons.pencilSimple,
  'sun' => AppIcons.sun,
  'quotes' => AppIcons.quotes,
  'star' => AppIcons.star,
  'heart' => AppIcons.heart,
  'bell' => AppIcons.bell,
  'musicNotes' => AppIcons.musicNotes,
  'file' => AppIcons.file,
  _ => AppIcons.squaresFour,
};

/// 画插件 ui.rfwtxt 里的一个组件（`Page` 或 `HomeWidget`）。插件出错时在下面列出错误，方便排查
class PluginView extends ConsumerWidget {
  const PluginView({
    super.key,
    required this.module,
    required this.widget,
    this.fill = false,
  });

  final PluginModule module;
  final String widget;

  /// 页面：占满；首页小组件：按内容高度
  final bool fill;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 首页小组件 needsInit，页面在 ModuleGate 后面，到这里时模块已经初始化好
    ref.watch(moduleIsReadyProvider(module.id));
    final inst = module.instance;
    if (inst == null) return const SizedBox.shrink();
    inst.toastSink = (m) => AppToast.show(context, m);
    final view = RemoteWidget(
      runtime: inst.rfw,
      data: inst.content,
      widget: FullyQualifiedWidgetName(PluginInstance.pluginLib, widget),
      onEvent: inst.dispatch,
    );
    return ValueListenableBuilder<List<String>>(
      valueListenable: inst.errors,
      builder: (context, errors, child) {
        if (errors.isEmpty) return child!;
        final t = context.tokens;
        final list = Text(
          errors.reversed.take(3).join('\n'),
          maxLines: 6,
          overflow: TextOverflow.ellipsis,
          style: t.text.caption.copyWith(color: t.colors.dangerInk),
        );
        return fill
            ? Column(
                children: [
                  Expanded(child: child!),
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: list,
                  ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  child!,
                  const SizedBox(height: AppSpacing.sm),
                  list,
                ],
              );
      },
      child: view,
    );
  }
}
