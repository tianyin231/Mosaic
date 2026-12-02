import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/app/plugins/plugin_files.dart';
import 'package:mosaic/app/plugins/plugin_icons.dart';
import 'package:mosaic/app/plugins/plugin_instance.dart';
import 'package:mosaic/app/plugins/plugin_manifest.dart';
import 'package:mosaic/app/plugins/plugin_package.dart';
import 'package:mosaic/app/plugins/plugin_store.dart';
import 'package:mosaic/app/plugins/plugin_ui.dart';
import 'package:mosaic/app/plugins/plugin_view.dart';
import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/core/module/module_context.dart';
import 'package:mosaic/core/module/module_providers.dart';
import 'package:mosaic/design/components/home_widget_card.dart';

/// 把一个脚本插件包装成普通模块（ADR-0014）：和原生插件走同样的挂载点、同一个管理页、同样懒初始化。
///
/// 界面和脚本在初始化时才读；换新版本时是一个新的 [PluginModule]
class PluginModule extends AppModule {
  PluginModule(this.plugin, this._services);

  final InstalledPlugin plugin;
  final PluginServices _services;

  PluginInstance? _instance;

  /// 正在运行的实例；没初始化、已经关掉时是 null
  PluginInstance? get instance => _instance;

  PluginManifest get manifest => plugin.manifest;

  @override
  String get id => manifest.id;

  @override
  String title(BuildContext context) => manifest.name;

  @override
  String? description(BuildContext context) => manifest.description;

  @override
  PluginInfo get pluginInfo => manifest.info;

  @override
  IconData get icon => pluginIcon(manifest.icon);

  @override
  List<RouteBase> get routes => [
    if (manifest.page)
      GoRoute(
        path: '/$id',
        builder: (context, state) =>
            PluginView(module: this, widget: PluginLibraries.page, page: true),
      ),
  ];

  @override
  List<HomeWidgetSpec> homeWidgets(BuildContext context) {
    final widget = manifest.homeWidget;
    return [
      if (widget != null)
        HomeWidgetSpec(
          id: 'main',
          title: widget.title,
          size: widget.wide ? HomeWidgetSize.wide : HomeWidgetSize.small,
          builder: (context) => HomeWidgetCard(
            title: widget.title,
            child: PluginView(module: this, widget: PluginLibraries.homeWidget),
          ),
        ),
    ];
  }

  @override
  List<AppCommand> commands(BuildContext context) => [
    for (final c in manifest.commands)
      AppCommand(
        id: c.id,
        title: c.title,
        icon: icon,
        keywords: c.keywords,
        run: (context) => unawaited(_runCommand(context, c.id)),
      ),
  ];

  Future<void> _runCommand(BuildContext context, String commandId) async {
    final runtime = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(moduleRuntimeProvider);
    await runtime.ensureInitialized(id);
    final instance = _instance;
    if (instance == null) return;
    final stopped = instance.status.value.stopped;
    // 停下来了：命令没反应会让人摸不着头脑
    if (stopped != null) {
      _services.toast(stopped);
    } else {
      instance.runCommand(commandId);
    }
  }

  @override
  Future<void> init(ModuleContext context) async {
    final ui = await plugin.read(PluginPackage.uiFile);
    final script = await plugin.read(PluginPackage.scriptFile);
    _instance = PluginInstance(
      manifest: manifest,
      services: _services,
      settings: context.settings,
      images: PluginImages(
        Directory.fromUri(context.dataDir.uri.resolve('images/')),
      ),
      sounds: PluginSounds(
        Directory.fromUri(context.dataDir.uri.resolve('sounds/')),
      ),
      log: context.log,
    )..start(ui: ui, script: script);
  }

  @override
  Future<void> dispose() async {
    _instance?.dispose();
    _instance = null;
  }
}
