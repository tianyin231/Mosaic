import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_js/flutter_js.dart';
import 'package:rfw/formats.dart' show parseLibraryFile;
import 'package:logging/logging.dart';
import 'package:rfw/rfw.dart';

import 'package:mosaic/app/plugins/plugin_store.dart';
import 'package:mosaic/app/plugins/plugin_widgets.dart';
import 'package:mosaic/core/log/log.dart';
import 'package:mosaic/core/services/settings/settings.dart';

/// 插件运行时测到的数字（插件实验室里显示）
class PluginMetrics {
  int uiParseMs = 0;
  int jsStartMs = 0;
  int lastEventMs = 0;
  int events = 0;
}

/// 一个正在运行的插件（插件验证 spike）：
/// - 界面：rfw 的 [Runtime]，里面有 core（基础排版，去掉了能自己联网的 Image / Container）、
///   mosaic（我们的设计组件）、plugin（插件的 ui.rfwtxt）三个库；数据放在 [content]
/// - 逻辑：QuickJS（flutter_js），先放进 `mosaic` 接口（[_prelude]），再跑插件的 main.js
///
/// JS 和 Dart 之间只通过 `sendMessage('mosaic', JSON)` 一个通道说话，接口在这里统一检查权限。
class PluginInstance {
  PluginInstance(this.plugin, {required this.settings})
    : _log = appLogger('plugin.${plugin.manifest.id}');

  final InstalledPlugin plugin;

  /// 插件自己的设置命名空间（就是模块 id），`mosaic.storage` 存在这里
  final ScopedSettings settings;

  final Logger _log;

  final Runtime rfw = Runtime();
  final DynamicContent content = DynamicContent();
  final PluginMetrics metrics = PluginMetrics();

  /// 出过的错（界面上显示，方便写插件的人排查）
  final ValueNotifier<List<String>> errors = ValueNotifier(const []);

  /// 插件要弹轻提示时调用（由当前显示插件界面的地方设置）
  void Function(String message)? toastSink;

  JavascriptRuntime? _js;
  bool _disposed = false;

  static const LibraryName coreLib = LibraryName(<String>['core']);
  static const LibraryName mosaicLib = LibraryName(<String>['mosaic']);
  static const LibraryName pluginLib = LibraryName(<String>['plugin']);

  bool can(String permission) =>
      plugin.manifest.permissions.contains(permission);

  Future<void> start() async {
    final sw = Stopwatch()..start();
    final uiText = await plugin.ui.readAsString();
    rfw
      ..update(coreLib, safeCoreWidgets())
      ..update(mosaicLib, mosaicWidgets())
      ..update(pluginLib, parseLibraryFile(uiText));
    metrics.uiParseMs = sw.elapsedMilliseconds;

    sw.reset();
    final script = await plugin.script.exists()
        ? await plugin.script.readAsString()
        : '';
    // 不打开 flutter_js 自带的 fetch / XMLHttpRequest：联网只能走 mosaic.fetch（要检查权限）
    final js = getJavascriptRuntime(xhr: false);
    _js = js;
    js.onMessage('mosaic', _onMessage);
    _eval(_prelude, 'mosaic-prelude.js');
    _eval(script, 'main.js');
    metrics.jsStartMs = sw.elapsedMilliseconds;
  }

  /// 界面上触发了事件（按钮的 `event "名字" {参数}`）
  void dispatch(String name, DynamicMap args) {
    final sw = Stopwatch()..start();
    _eval(
      '__mosaicEvent(${jsonEncode(name)}, ${jsonEncode(args)})',
      'event:$name',
    );
    metrics
      ..lastEventMs = sw.elapsedMilliseconds
      ..events += 1;
  }

  /// 命令面板里的命令
  void runCommand(String id) =>
      _eval('__mosaicCommand(${jsonEncode(id)})', 'command:$id');

  void _eval(String code, String source) {
    final js = _js;
    if (js == null || _disposed) return;
    final r = js.evaluate(code, sourceUrl: source);
    if (r.isError) _error('$source：${r.stringResult}');
    js.executePendingJob();
  }

  void _error(String message) {
    _log.warning(message);
    errors.value = [...errors.value, message];
  }

  /// JS 调过来的接口。返回值会原样交给 JS（都用 JSON 文本，JS 那边再 parse）
  Object? _onMessage(dynamic raw) {
    if (raw is! Map) return null;
    switch (raw['op']) {
      case 'setState':
        final patch = raw['patch'];
        if (patch is Map) {
          for (final MapEntry(:key, :value) in patch.entries) {
            if (key is String && value is Object) content.update(key, value);
          }
        }
      case 'toast':
        toastSink?.call('${raw['text']}');
      case 'log':
        _log.info('${raw['text']}');
      case 'error':
        _error('${raw['text']}');
      case 'storageGet':
        if (!can('storage')) {
          _error(
            '没有 storage 权限，不能用 mosaic.storage（在 plugin.json 的 permissions 里加上）',
          );
          return '';
        }
        return settings.getString('data.${raw['key']}') ?? '';
      case 'storageSet':
        if (!can('storage')) {
          _error('没有 storage 权限，不能用 mosaic.storage');
          return null;
        }
        unawaited(settings.setString('data.${raw['key']}', '${raw['value']}'));
      case 'fetch':
        unawaited(_fetch(raw['id'], '${raw['url']}'));
    }
    return null;
  }

  Future<void> _fetch(Object? id, String url) async {
    void settle(bool ok, String value) => _eval(
      '__mosaicResolve(${jsonEncode(id)}, $ok, ${jsonEncode(value)})',
      'fetch',
    );
    if (!can('network')) {
      settle(false, '没有 network 权限（在 plugin.json 的 permissions 里加上）');
      return;
    }
    final uri = Uri.tryParse(url);
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) {
      settle(false, '地址不对：$url');
      return;
    }
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final req = await client.getUrl(uri);
      final res = await req.close();
      final body = await res.transform(utf8.decoder).join();
      if (res.statusCode >= 400) {
        settle(false, 'HTTP ${res.statusCode}');
      } else {
        settle(true, body);
      }
    } on Object catch (e) {
      settle(false, '$e');
    } finally {
      client.close();
    }
  }

  void dispose() {
    _disposed = true;
    _js?.dispose();
    _js = null;
    rfw.dispose();
    errors.dispose();
  }

  /// 插件能用的 `mosaic` 接口（JS 这边的样子，docs 以后单独写）
  static const String _prelude = r'''
var __mosaicHandlers = {};
var __mosaicCommands = {};
var __mosaicPending = {};
var __mosaicSeq = 0;
function __mosaicSend(msg) { return sendMessage('mosaic', JSON.stringify(msg)); }
var mosaic = {
  setState: function (patch) { __mosaicSend({ op: 'setState', patch: patch }); },
  toast: function (text) { __mosaicSend({ op: 'toast', text: String(text) }); },
  log: function () { __mosaicSend({ op: 'log', text: Array.prototype.map.call(arguments, String).join(' ') }); },
  storage: {
    get: function (key) {
      var r = __mosaicSend({ op: 'storageGet', key: String(key) });
      return (r === undefined || r === null || r === '') ? undefined : JSON.parse(r);
    },
    set: function (key, value) { __mosaicSend({ op: 'storageSet', key: String(key), value: JSON.stringify(value) }); },
  },
  fetch: function (url) {
    return new Promise(function (resolve, reject) {
      var id = ++__mosaicSeq;
      __mosaicPending[id] = { resolve: resolve, reject: reject };
      __mosaicSend({ op: 'fetch', id: id, url: String(url) });
    });
  },
  on: function (name, fn) { __mosaicHandlers[name] = fn; },
  onCommand: function (id, fn) { __mosaicCommands[id] = fn; },
};
function __mosaicReport(e) { __mosaicSend({ op: 'error', text: String(e) + (e && e.stack ? '\n' + e.stack : '') }); }
function __mosaicCall(fn, arg) {
  try {
    var r = fn(arg);
    if (r && typeof r.then === 'function') r.then(null, __mosaicReport);
  } catch (e) { __mosaicReport(e); }
}
function __mosaicEvent(name, args) {
  var f = __mosaicHandlers[name];
  if (f) __mosaicCall(f, args); else __mosaicReport('界面触发了事件「' + name + '」，但 main.js 里没有 mosaic.on("' + name + '", ...)');
}
function __mosaicCommand(id) {
  var f = __mosaicCommands[id];
  if (f) __mosaicCall(f); else __mosaicReport('命令「' + id + '」没有对应的 mosaic.onCommand');
}
function __mosaicResolve(id, ok, value) {
  var p = __mosaicPending[id];
  delete __mosaicPending[id];
  if (p) { if (ok) p.resolve(value); else p.reject(new Error(value)); }
}
''';
}
