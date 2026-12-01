import 'dart:async';
import 'dart:convert';
import 'dart:io' show HttpException;

import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';
import 'package:rfw/rfw.dart';

import 'package:mosaic/app/plugins/engine/js_engine.dart';
import 'package:mosaic/app/plugins/plugin_fetch.dart';
import 'package:mosaic/app/plugins/plugin_manifest.dart';
import 'package:mosaic/app/plugins/plugin_package.dart';
import 'package:mosaic/app/plugins/plugin_prelude.dart';
import 'package:mosaic/app/plugins/plugin_ui.dart';
import 'package:mosaic/app/plugins/plugin_widgets.dart';
import 'package:mosaic/core/module/plugin_info.dart';
import 'package:mosaic/core/services/settings/settings.dart';
import 'package:mosaic/l10n/l10n.dart';

/// 插件运行时用到的外面的东西
@immutable
class PluginServices {
  const PluginServices({
    required this.l10n,
    required this.createEngine,
    required this.fetch,
    required this.toast,
    required this.copy,
    this.now = DateTime.now,
  });

  final AppLocalizations l10n;
  final JsEngineFactory createEngine;
  final PluginFetcher fetch;
  final void Function(String message) toast;

  /// 写剪贴板
  final void Function(String text) copy;

  /// 现在的时间（测试里换成固定的）
  final DateTime Function() now;
}

/// 插件现在怎么样：出过的错、有没有停下来
@immutable
class PluginStatus {
  const PluginStatus({this.problems = const [], this.stopped});

  /// 最近出过的错（新的在后面），显示在插件界面下面，方便写插件的人排查
  final List<String> problems;

  /// 停下来了：为什么（卡住、内存用超、界面文件不对……）。null 是正常
  final String? stopped;
}

/// 一个正在运行的脚本插件（ADR-0014、ADR-0015）。
///
/// - 界面：rfw 的 [Runtime]，里面有 core、mosaic、plugin（ui.rfwtxt）三个库；数据在 [content]
/// - 逻辑：[JsEngine]，先跑 [pluginPrelude] 放好 `mosaic` 接口，再跑 main.js
///
/// **JS 只能通过 [_onMessage] 一个口子调用 App，权限都在这里检查。**
class PluginInstance {
  PluginInstance({
    required this.manifest,
    required this.services,
    required this.settings,
    required this.log,
  });

  final PluginManifest manifest;
  final PluginServices services;

  /// 插件自己的设置命名空间，`mosaic.storage` 存在里面的 `data.*`
  final ScopedSettings settings;
  final Logger log;

  final Runtime rfw = Runtime();
  final DynamicContent content = DynamicContent();
  final ValueNotifier<PluginStatus> status = ValueNotifier(
    const PluginStatus(),
  );

  /// 有能画的界面（没有 ui.rfwtxt、或者写错了时没有）
  bool hasUi = false;

  static const int _maxProblems = 20;

  /// 定时器：最多几个、单次最短多久、重复的最短多久
  static const int maxTimers = 32;
  static const Duration minDelay = Duration(milliseconds: 10);
  static const Duration minInterval = Duration(milliseconds: 100);

  /// 定时任务在 [_busyWindow] 里一共跑了 [_busyLimit] 以上：界面会一顿一顿的，停下来
  static const Duration _busyWindow = Duration(seconds: 10);
  static const Duration _busyLimit = Duration(seconds: 5);

  /// 用户点了之后多久以内可以写剪贴板（留出联网拿到结果的时间）
  static const Duration copyWindow = Duration(seconds: 5);
  static const int maxCopyLength = 100000;

  final Map<int, Timer> _timers = {};

  /// 最近的定时任务：什么时候跑的、跑了多久
  final List<(DateTime, Duration)> _timerRuns = [];

  /// 用户上次在这个插件里操作（点按钮、执行命令）的时间
  DateTime? _lastUserAction;

  JsEngine? _engine;
  bool _disposed = false;

  AppLocalizations get _l10n => services.l10n;

  bool get isRunning => !_disposed && status.value.stopped == null;

  /// 加载界面、跑脚本。插件自己的错不抛出来，记在 [status] 里
  void start({required String? ui, required String? script}) {
    if (ui != null) {
      try {
        rfw
          ..update(PluginLibraries.core, pluginCoreWidgets())
          ..update(PluginLibraries.mosaic, pluginMosaicWidgets())
          ..update(PluginLibraries.plugin, parsePluginUi(ui, manifest, _l10n));
        hasUi = true;
      } on PluginFormatException catch (e) {
        _stop(e.message);
        return;
      }
    }
    _engine = services.createEngine(
      onMessage: _onMessage,
      onFailure: _onFailure,
      onConsole: log.info,
    );
    _run(pluginPrelude(api: manifest.api), source: 'mosaic');
    if (script != null) _run(script, source: PluginPackage.scriptFile);
  }

  /// 界面上触发了事件（按钮的 `event "名字" { 参数 }`）
  void dispatch(String name, DynamicMap args) {
    _lastUserAction = services.now();
    // 参数转两次 JSON：里面那层由脚本自己 parse，不会被当成代码
    final json = jsonEncode(args, toEncodable: (_) => null);
    _run(
      '__mosaic.event(${jsonEncode(name)}, ${jsonEncode(json)})',
      source: 'event $name',
    );
  }

  /// 命令面板里的命令
  void runCommand(String id) {
    _lastUserAction = services.now();
    _run('__mosaic.command(${jsonEncode(id)})', source: 'command $id');
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _cancelTimers();
    _engine?.dispose();
    _engine = null;
    rfw.dispose();
    status.dispose();
  }

  void _run(String code, {required String source}) {
    if (!isRunning) return;
    try {
      _engine?.run(code, source: source);
    } on JsFailure catch (e) {
      _onFailure(e);
    }
  }

  void _onFailure(JsFailure e) {
    if (!isRunning) return;
    switch (e.kind) {
      case JsFailureKind.script:
        _problem(e.message);
      case JsFailureKind.hung:
        log.warning('卡住了，已经停下：${e.message}');
        _stop(_l10n.shell_pluginHung);
      case JsFailureKind.memory:
        log.warning('内存用超了，已经停下：${e.message}');
        _stop(_l10n.shell_pluginOutOfMemory);
    }
  }

  void _problem(String message) {
    log.warning(message);
    if (_disposed) return;
    final all = [...status.value.problems, message];
    status.value = PluginStatus(
      problems: all.length > _maxProblems
          ? all.sublist(all.length - _maxProblems)
          : all,
      stopped: status.value.stopped,
    );
  }

  /// 停下来：脚本不再跑，界面留着最后的样子，等用户「重新启动」
  void _stop(String reason) {
    if (_disposed) return;
    status.value = PluginStatus(
      problems: status.value.problems,
      stopped: reason,
    );
    _cancelTimers();
    // 可能正在引擎的回调里，等这一轮结束再释放
    final engine = _engine;
    _engine = null;
    if (engine != null) scheduleMicrotask(engine.dispose);
  }

  bool _allowed(PluginPermission permission, String what) {
    if (manifest.permissions.contains(permission)) return true;
    _problem(_l10n.shell_pluginNeedsPermission(what, permission.name));
    return false;
  }

  /// 脚本调过来的**唯一**入口。返回文字或 null（脚本那边再 parse）
  String? _onMessage(String text) {
    if (!isRunning) return null;
    final Object? m = jsonDecode(text);
    if (m is! Map<String, Object?>) return null;
    switch (m['op']) {
      case 'setState':
        _setState(m['patch']);
      case 'toast':
        services.toast('${m['text']}');
      case 'log':
        log.info('${m['text']}');
      case 'error':
        _problem('${m['text']}'.trim());
      case 'unhandled':
        _problem(
          m['kind'] == 'command'
              ? _l10n.shell_pluginUnhandledCommand('${m['name']}')
              : _l10n.shell_pluginUnhandledEvent('${m['name']}'),
        );
      case 'storageGet':
        if (!_allowed(PluginPermission.storage, 'mosaic.storage')) return null;
        return settings.getString('data.${m['key']}');
      case 'storageSet':
        if (!_allowed(PluginPermission.storage, 'mosaic.storage')) return null;
        unawaited(settings.setString('data.${m['key']}', '${m['value']}'));
      case 'fetch':
        unawaited(_fetch(m['id'], '${m['url']}'));
      case 'copy':
        return _copy('${m['text']}') ? 'ok' : null;
      case 'timerStart':
        return _startTimer(m['id'], m['delay'], repeat: m['repeat'] == true)
            ? 'ok'
            : null;
      case 'timerStop':
        _timers.remove(m['id'])?.cancel();
    }
    return null;
  }

  bool _copy(String text) {
    if (!_allowed(PluginPermission.clipboardWrite, 'mosaic.copy')) return false;
    final last = _lastUserAction;
    // 不然插件可以在后台偷偷换掉用户复制的内容（比如换成别人的收款地址）
    if (last == null || services.now().difference(last) > copyWindow) {
      _problem(_l10n.shell_pluginCopyNeedsTap);
      return false;
    }
    if (text.length > maxCopyLength) {
      _problem(_l10n.shell_pluginCopyTooLong(maxCopyLength));
      return false;
    }
    services.copy(text);
    return true;
  }

  bool _startTimer(Object? id, Object? delay, {required bool repeat}) {
    if (id is! int || delay is! int) return false;
    final name = repeat ? 'setInterval' : 'setTimeout';
    if (!_allowed(PluginPermission.timer, name)) return false;
    if (_timers.length >= maxTimers) {
      _problem(_l10n.shell_pluginTooManyTimers(maxTimers));
      return false;
    }
    final wanted = Duration(milliseconds: delay);
    final shortest = repeat ? minInterval : minDelay;
    final wait = wanted < shortest ? shortest : wanted;
    _timers[id] = repeat
        ? Timer.periodic(wait, (_) => _fireTimer(id))
        : Timer(wait, () {
            _timers.remove(id);
            _fireTimer(id);
          });
    return true;
  }

  void _fireTimer(int id) {
    if (!isRunning) return;
    final sw = Stopwatch()..start();
    _run('__mosaic.timer($id)', source: 'timer');
    _checkBusy(sw.elapsed);
  }

  /// 每次都不到一秒、不会被打断，但一直跑：也会把界面拖得一顿一顿的
  void _checkBusy(Duration spent) {
    final now = services.now();
    _timerRuns
      ..add((now, spent))
      ..removeWhere((r) => now.difference(r.$1) > _busyWindow);
    final total = _timerRuns.fold(Duration.zero, (sum, r) => sum + r.$2);
    if (total <= _busyLimit || !isRunning) return;
    log.warning('定时任务 10 秒里跑了 ${total.inMilliseconds} 毫秒，已经停下');
    _stop(_l10n.shell_pluginBusy);
  }

  void _cancelTimers() {
    for (final t in _timers.values) {
      t.cancel();
    }
    _timers.clear();
  }

  void _setState(Object? patch) {
    if (patch is! Map<String, Object?>) {
      _problem(_l10n.shell_pluginBadState);
      return;
    }
    for (final MapEntry(:key, :value) in patch.entries) {
      // rfw 不认识 null（调试版会断言失败）
      if (value == null || _hasNull(value)) {
        _problem(_l10n.shell_pluginNullInState(key));
      } else {
        content.update(key, value);
      }
    }
  }

  static bool _hasNull(Object? v) => switch (v) {
    null => true,
    Map<String, Object?>() => v.values.any(_hasNull),
    List<Object?>() => v.any(_hasNull),
    _ => false,
  };

  Future<void> _fetch(Object? id, String url) async {
    void settle(bool ok, String value) => _run(
      '__mosaic.settle(${jsonEncode(id)}, $ok, ${jsonEncode(value)})',
      source: 'fetch',
    );
    // 先让出去：脚本那边的 Promise 还没建好
    await null;
    if (!_allowed(PluginPermission.network, 'mosaic.fetch')) {
      settle(
        false,
        _l10n.shell_pluginNeedsPermission(
          'mosaic.fetch',
          PluginPermission.network.name,
        ),
      );
      return;
    }
    final uri = Uri.tryParse(url);
    if (uri == null ||
        uri.host.isEmpty ||
        (uri.scheme != 'https' && uri.scheme != 'http')) {
      settle(false, _l10n.shell_pluginBadUrl(url));
      return;
    }
    try {
      settle(true, await services.fetch(uri));
    } on Object catch (e) {
      log.info('mosaic.fetch $url 失败：$e');
      settle(false, e is HttpException ? e.message : '$e');
    }
  }
}
