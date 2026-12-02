import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/app/plugins/installed_plugins.dart';
import 'package:mosaic/app/plugins/plugin_manifest.dart';
import 'package:mosaic/app/plugins/plugin_package.dart';
import 'package:mosaic/app/plugins/plugin_store.dart';
import 'package:mosaic/app/plugins/plugin_toast.dart';
import 'package:mosaic/core/log/log.dart';
import 'package:mosaic/core/module/plugin_info.dart';
import 'package:mosaic/core/module/plugin_logs.dart';
import 'package:mosaic/core/services/settings/settings.dart';
import 'package:mosaic/l10n/l10n.dart';

final _log = appLogger('plugins');

/// 开发模式（P4-5b，电脑上）：插件连接的文件夹，插件 id → 路径。
///
/// 存在设置 `shell.pluginFolders` 里，App 重新打开还连着
final pluginFoldersController =
    NotifierProvider<PluginFoldersController, Map<String, String>>(
      PluginFoldersController.new,
    );

class PluginFoldersController extends Notifier<Map<String, String>> {
  static const String key = 'pluginFolders';

  ScopedSettings get _settings =>
      ref.read(settingsServiceProvider).scope('shell');

  @override
  Map<String, String> build() {
    final saved = ref.watch(settingsServiceProvider).scope('shell');
    final text = saved.getString(key);
    if (text == null) return const {};
    try {
      final json = jsonDecode(text);
      if (json is Map) {
        return Map.unmodifiable({
          for (final MapEntry(:key, :value) in json.entries)
            if (key is String && value is String) key: value,
        });
      }
    } on FormatException catch (e) {
      _log.warning('连接的插件文件夹读不出来：$e');
    }
    return const {};
  }

  Future<void> connect(String id, String path) async {
    if (state[id] == path) return;
    state = Map.unmodifiable({...state, id: path});
    await _save();
  }

  Future<void> disconnect(String id) async {
    if (!state.containsKey(id)) return;
    state = Map.unmodifiable({...state}..remove(id));
    await _save();
  }

  Future<void> _save() => state.isEmpty
      ? _settings.remove(key)
      : _settings.setString(key, jsonEncode(state));
}

/// 盯着一个文件夹，里面有变化就来一个事件。测试里换成假的
final pluginFolderEventsProvider =
    Provider<Stream<FileSystemEvent> Function(String path)>(
      (ref) =>
          (path) => Directory(path).watch(),
    );

/// 读连接的文件夹里的插件。测试里换成能控制快慢的
final pluginFolderReaderProvider =
    Provider<Future<PluginPackage> Function(Directory dir)>(
      (ref) =>
          (dir) => PluginPackage.fromDirectory(
            dir,
            lookupAppLocalizations(appSupportedLocales.first),
          ),
    );

/// 文件夹变了以后等多久再看：编辑器保存一次常常连着写好几下
final pluginFolderDebounceProvider = Provider<Duration>(
  (ref) => const Duration(milliseconds: 300),
);

/// 盯着连接的文件夹，改了就检查、重新装上。App 第一帧之后读它一次就开始（`app.dart`）
final pluginFolderWatcherProvider = Provider<PluginFolderWatcher>((ref) {
  final watcher = PluginFolderWatcher._(ref);
  ref.onDispose(watcher._dispose);
  ref.listen(
    pluginFoldersController,
    (_, folders) => watcher._update(folders),
    fireImmediately: true,
  );
  return watcher;
});

/// 开发模式的自动刷新（P4-5b）。文件夹里的插件改了：
///
/// - 写错了（导入会失败的）、id 改了：不装，原因写进调试日志，弹一句
/// - **要了新的权限：不装**，要用户在插件详情里「重新导入」确认（文件夹可能被别的程序改了）
/// - 内容和装着的一样：什么都不做（编辑器存了没改的文件、App 刚打开时对一遍）
/// - 别的：重新装上，插件马上重新跑（调试日志里有「装上了」）
class PluginFolderWatcher {
  PluginFolderWatcher._(this._ref);

  final Ref _ref;
  final Map<String, _Watch> _watches = {};

  AppLocalizations get _l10n =>
      lookupAppLocalizations(appSupportedLocales.first);

  /// 正在盯着的插件
  @visibleForTesting
  Set<String> get watching => _watches.keys.toSet();

  /// 等到没有要对的（测试用）
  @visibleForTesting
  Future<void> get idle async {
    while (_watches.values.any((w) => w.running || w.timer?.isActive == true)) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }

  void _update(Map<String, String> folders) {
    for (final id in _watches.keys.toList()) {
      if (folders[id] != _watches[id]!.path) _watches.remove(id)!.close();
    }
    for (final MapEntry(key: id, value: path) in folders.entries) {
      if (_watches.containsKey(id)) continue;
      final w = _Watch(id, path);
      _watches[id] = w;
      _listen(w);
      // App 关着的时候可能改过：先对一遍（一样就什么都不做）
      _schedule(w);
    }
  }

  void _listen(_Watch w) {
    try {
      w.sub = _ref
          .read(pluginFolderEventsProvider)(w.path)
          .listen(
            (_) => _schedule(w),
            // 一般是文件夹被删掉、挪走了：再看一遍，告诉用户
            onError: (Object e) {
              _log.warning('盯不住插件 ${w.id} 的文件夹：$e');
              _schedule(w);
            },
          );
    } on Object catch (e) {
      _log.warning('盯不住插件 ${w.id} 的文件夹：$e');
      _schedule(w);
    }
  }

  void _schedule(_Watch w) {
    if (w.closed) return;
    w.timer?.cancel();
    w.timer = Timer(
      _ref.read(pluginFolderDebounceProvider),
      () => unawaited(_run(w)),
    );
  }

  /// 一个插件同一时间只对一遍；对的时候又变了，对完再来一遍
  Future<void> _run(_Watch w) async {
    if (w.running) {
      w.again = true;
      return;
    }
    w.running = true;
    try {
      do {
        w.again = false;
        try {
          await _sync(w);
        } on Object catch (e, s) {
          _log.warning('自动重新装插件 ${w.id} 失败', e, s);
        }
      } while (w.again && !w.closed);
    } finally {
      w.running = false;
    }
  }

  Future<void> _sync(_Watch w) async {
    final installed = _installed(w.id);
    if (w.closed || installed == null) return;
    final l10n = _l10n;
    final dir = Directory(w.path);
    final PluginPackage package;
    try {
      if (!await dir.exists()) {
        return _fail(w, installed, l10n.shell_pluginFolderMissing(w.path));
      }
      package = await _ref.read(pluginFolderReaderProvider)(dir);
    } on PluginFormatException catch (e) {
      return _fail(w, installed, e.message);
    } on FileSystemException {
      return _fail(w, installed, l10n.shell_pluginFolderUnreadable);
    }
    if (w.closed) return;
    final manifest = package.manifest;
    if (manifest.id != w.id) {
      return _fail(
        w,
        installed,
        l10n.shell_pluginFolderIdChanged(manifest.id, w.id),
      );
    }
    if (await _sameAs(package, installed)) return;
    final added = [
      for (final p in PluginPermission.values)
        if (manifest.permissions.contains(p) &&
            !installed.manifest.permissions.contains(p))
          p.name,
    ];
    if (added.isNotEmpty) {
      return _fail(
        w,
        installed,
        l10n.shell_pluginFolderNewPermissions(added.join('、')),
        level: PluginLogLevel.warning,
      );
    }
    if (w.closed) return;
    try {
      await _ref.read(pluginInstallerProvider).install(package);
    } on PluginFormatException catch (e) {
      return _fail(w, installed, e.message);
    } on FileSystemException {
      return _fail(w, installed, l10n.shell_pluginWriteFailed);
    }
    _ref.read(pluginToastProvider)(
      l10n.shell_pluginFolderReloaded(manifest.name),
    );
  }

  InstalledPlugin? _installed(String id) {
    for (final m in _ref.read(installedPluginsProvider)) {
      if (m.id == id) return m.plugin;
    }
    return null;
  }

  /// 读不出装着的（比如正好在换新版本）：当作不一样，装一遍
  static Future<bool> _sameAs(
    PluginPackage package,
    InstalledPlugin installed,
  ) async {
    try {
      for (final name in PluginPackage.fileNames) {
        if (package.files[name] != await installed.read(name)) return false;
      }
      return true;
    } on FileSystemException {
      return false;
    }
  }

  void _fail(
    _Watch w,
    InstalledPlugin installed,
    String reason, {
    PluginLogLevel level = PluginLogLevel.error,
  }) {
    final l10n = _l10n;
    _ref
        .read(pluginLogBookProvider)
        .add(w.id, level, l10n.shell_pluginFolderNotApplied(reason));
    _ref.read(pluginToastProvider)(
      l10n.shell_pluginFolderNotAppliedToast(installed.manifest.name),
    );
  }

  void _dispose() {
    for (final w in _watches.values) {
      w.close();
    }
    _watches.clear();
  }
}

class _Watch {
  _Watch(this.id, this.path);

  final String id;
  final String path;
  StreamSubscription<FileSystemEvent>? sub;
  Timer? timer;
  bool running = false;
  bool again = false;
  bool closed = false;

  void close() {
    closed = true;
    timer?.cancel();
    unawaited(sub?.cancel());
  }
}

/// 新建插件用的模板：`docs/plugins/template/`，打包在 App 里（pubspec 的 assets）
final pluginTemplateProvider = Provider<Future<Map<String, String>> Function()>(
  (ref) =>
      () async => {
        for (final name in PluginPackage.fileNames)
          // 不缓存：很少用；测试里缓存的 Future 会留在上一个测试的假时钟里，永远等不到
          name: await rootBundle.loadString(
            'docs/plugins/template/$name',
            cache: false,
          ),
      },
);

/// 模板里的 id 和名字，新建时换成用户填的
const String pluginTemplateId = 'myplugin';
const String pluginTemplateName = '我的插件';

/// 把模板的 id（[pluginTemplateId]）和名字（[pluginTemplateName]）换成新插件的。
/// 名字按 JSON 的规则转义（rfw 的字符串也一样），引号、反斜杠不会把文件弄坏
Map<String, String> fillPluginTemplate(
  Map<String, String> template, {
  required String id,
  required String name,
}) {
  final quoted = jsonEncode(name);
  final escaped = quoted.substring(1, quoted.length - 1);
  return {
    for (final MapEntry(key: file, value: text) in template.entries)
      file: text
          .replaceAll('"$pluginTemplateId"', '"$id"')
          .replaceAll(pluginTemplateName, escaped),
  };
}
