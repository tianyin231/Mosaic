import 'package:rfw/formats.dart';

import 'package:mosaic/app/plugins/plugin_manifest.dart';
import 'package:mosaic/app/plugins/plugin_widgets.dart';
import 'package:mosaic/l10n/l10n.dart';

/// 插件界面里用到的三个库的名字
abstract final class PluginLibraries {
  static const LibraryName core = LibraryName(<String>['core']);
  static const LibraryName mosaic = LibraryName(<String>['mosaic']);

  /// 插件自己的 ui.rfwtxt
  static const LibraryName plugin = LibraryName(<String>['plugin']);

  static const String page = 'Page';
  static const String homeWidget = 'HomeWidget';
}

/// 解析并检查插件的 `ui.rfwtxt`（docs/plugins/ui.md）。
///
/// rfw 只在画的时候才发现「没有这个组件」，那时已经是红屏了，所以先在这里查出来：
/// 语法、import、用到的组件都认识、没有自己套自己、说明里要画的 `Page` / `HomeWidget` 都有。
/// 不对时抛 [PluginFormatException]
RemoteWidgetLibrary parsePluginUi(
  String text,
  PluginManifest manifest,
  AppLocalizations l10n,
) {
  final RemoteWidgetLibrary library;
  try {
    library = parseLibraryFile(text);
  } on ParserException catch (e) {
    throw PluginFormatException(l10n.shell_pluginUiSyntax(e.line, e.message));
  }

  final known = <String>{};
  var usesMosaic = false;
  for (final import in library.imports) {
    switch (import.name) {
      case PluginLibraries.core:
        known.addAll(pluginCoreWidgets().widgets.keys);
      case PluginLibraries.mosaic:
        known.addAll(pluginMosaicWidgets().widgets.keys);
        usesMosaic = true;
      default:
        throw PluginFormatException(
          l10n.shell_pluginUiUnknownImport(import.name.parts.join('.')),
        );
    }
  }

  final uses = {
    for (final w in library.widgets) w.name: _usedWidgets(w.root).toSet(),
  };
  for (final MapEntry(key: name, value: used) in uses.entries) {
    for (final w in used) {
      if (uses.containsKey(w)) continue;
      if (!known.contains(w)) {
        throw PluginFormatException(l10n.shell_pluginUiUnknownWidget(name, w));
      }
      // 写的接口版本低、却用了新组件：装到老的 App 上会出错，现在就说清楚
      final since = usesMosaic ? pluginWidgetSince[w] ?? 1 : 1;
      if (since > manifest.api) {
        throw PluginFormatException(l10n.shell_pluginNeedsApi(w, since));
      }
    }
    if (_reaches(uses, name, name, {})) {
      throw PluginFormatException(l10n.shell_pluginUiRecursive(name));
    }
  }

  for (final (needed, name) in [
    (manifest.page, PluginLibraries.page),
    (manifest.homeWidget != null, PluginLibraries.homeWidget),
  ]) {
    if (needed && !uses.containsKey(name)) {
      throw PluginFormatException(l10n.shell_pluginUiMissingWidget(name));
    }
  }
  return library;
}

/// 一段界面里用到的全部组件名
Iterable<String> _usedWidgets(Object? node) sync* {
  switch (node) {
    case ConstructorCall(:final name, :final arguments):
      yield name;
      yield* _usedWidgets(arguments);
    case Switch(:final input, :final outputs):
      yield* _usedWidgets(input);
      for (final o in outputs.values) {
        yield* _usedWidgets(o);
      }
    case Loop(:final input, :final output):
      yield* _usedWidgets(input);
      yield* _usedWidgets(output);
    case WidgetBuilderDeclaration(:final widget):
      yield* _usedWidgets(widget);
    case Map<Object?, Object?>():
      for (final v in node.values) {
        yield* _usedWidgets(v);
      }
    case List<Object?>():
      for (final v in node) {
        yield* _usedWidgets(v);
      }
  }
}

/// 从 [from] 用到的组件一路找下去，会不会用到 [target]
bool _reaches(
  Map<String, Set<String>> uses,
  String from,
  String target,
  Set<String> seen,
) {
  for (final next in uses[from] ?? const <String>{}) {
    if (next == target) return true;
    if (seen.add(next) && _reaches(uses, next, target, seen)) return true;
  }
  return false;
}
