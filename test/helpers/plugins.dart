import 'dart:convert';

import 'package:mosaic/app/plugins/plugin_package.dart';
import 'package:mosaic/l10n/l10n.dart';

/// 不用 BuildContext 的文案（插件的导入检查用）
final AppLocalizations pluginL10n = lookupAppLocalizations(
  appSupportedLocales.first,
);

/// 在内存里拼一个插件，只写关心的部分
PluginPackage testPlugin(
  String id, {
  Map<String, Object?> manifest = const {},
  String ui =
      'import core; import mosaic;\n'
      'widget Page = Label(text: "插件的页面");\n'
      'widget HomeWidget = Label(text: "插件的小组件");',
  String? js,
}) => PluginPackage.parse({
  PluginPackage.manifestFile: jsonEncode({
    'api': 1,
    'id': id,
    'name': '插件 $id',
    'version': '0.1.0',
    'page': true,
    ...manifest,
  }),
  PluginPackage.uiFile: ui,
  PluginPackage.scriptFile: ?js,
}, pluginL10n);
