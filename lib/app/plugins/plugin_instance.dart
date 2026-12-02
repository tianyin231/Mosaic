import 'dart:async';
import 'dart:convert';
import 'dart:io' show HttpException;

import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';
import 'package:rfw/rfw.dart';

import 'package:mosaic/app/plugins/engine/js_engine.dart';
import 'package:mosaic/app/plugins/plugin_fetch.dart';
import 'package:mosaic/app/plugins/plugin_files.dart';
import 'package:mosaic/app/plugins/plugin_manifest.dart';
import 'package:mosaic/app/plugins/plugin_notifications.dart';
import 'package:mosaic/app/plugins/plugin_package.dart';
import 'package:mosaic/app/plugins/plugin_prelude.dart';
import 'package:mosaic/app/plugins/plugin_ui.dart';
import 'package:mosaic/app/plugins/plugin_widgets.dart';
import 'package:mosaic/core/module/plugin_info.dart';
import 'package:mosaic/core/services/notifications/system_notifications.dart';
import 'package:mosaic/core/services/settings/settings.dart';
import 'package:mosaic/core/utils/text_decode.dart';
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
    required this.pickFile,
    required this.notifications,
    this.now = DateTime.now,
  });

  final AppLocalizations l10n;
  final JsEngineFactory createEngine;
  final PluginFetcher fetch;
  final void Function(String message) toast;

  /// 写剪贴板
  final void Function(String text) copy;

  /// 弹系统的选择框
  final PluginFilePicker pickFile;

  /// 系统通知（所有插件共用，按插件 id 分开记）
  final PluginNotifications notifications;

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
    required this.images,
    required this.log,
  });

  final PluginManifest manifest;
  final PluginServices services;

  /// 插件自己的设置命名空间，`mosaic.storage` 存在里面的 `data.*`
  final ScopedSettings settings;

  /// 用户选给它的图片
  final PluginImages images;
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

  /// 用户点了之后多久以内可以写剪贴板、弹选择框（留出联网拿到结果的时间）
  static const Duration tapWindow = Duration(seconds: 5);
  static const int maxCopyLength = 100000;

  /// 读的文本、选的图片最大多大；记着最近选的几个文件
  static const int maxTextBytes = 5 * 1024 * 1024;
  static const int maxImageBytes = 30 * 1024 * 1024;
  static const int _maxPicked = 20;

  /// 通知：标题、正文、id 最长多少字；最多排到多久以后
  static const int maxNotifyTitle = 100;
  static const int maxNotifyBody = 500;
  static const int maxNotifyId = 64;
  static const Duration maxNotifyAhead = Duration(days: 366);

  final Map<int, PickedPluginFile> _picked = {};
  int _nextPicked = 1;
  bool _picking = false;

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
          ..update(
            PluginLibraries.mosaic,
            pluginMosaicWidgets(imageFile: images.file),
          )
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
      case 'pickFile':
        unawaited(_answer(m['id'], () => _pickFile(m['types'])));
      case 'readFile':
        unawaited(_answer(m['id'], () => _readFile(m['file'])));
      case 'pickImage':
        unawaited(_answer(m['id'], _pickImage));
      case 'listImages':
        unawaited(
          _answer(m['id'], () async {
            _require(PluginPermission.pickFile, 'mosaic.images');
            return images.list();
          }),
        );
      case 'removeImage':
        unawaited(
          _answer(m['id'], () async {
            _require(PluginPermission.pickFile, 'mosaic.images');
            await images.remove('${m['image']}');
            return null;
          }),
        );
      case 'copy':
        return _copy('${m['text']}') ? 'ok' : null;
      case 'timerStart':
        return _startTimer(m['id'], m['delay'], repeat: m['repeat'] == true)
            ? 'ok'
            : null;
      case 'timerStop':
        _timers.remove(m['id'])?.cancel();
      case 'notify':
        unawaited(_answer(m['id'], () => _notify(m)));
      case 'notifyCancel':
        unawaited(_answer(m['id'], () => _notifyCancel(m['key'])));
    }
    return null;
  }

  /// 用户是不是刚在这个插件里点过
  bool _tapped(String what) {
    final last = _lastUserAction;
    if (last != null && services.now().difference(last) <= tapWindow) {
      return true;
    }
    _problem(_l10n.shell_pluginNeedsTap(what));
    return false;
  }

  bool _copy(String text) {
    if (!_allowed(PluginPermission.clipboardWrite, 'mosaic.copy')) return false;
    // 不然插件可以在后台偷偷换掉用户复制的内容（比如换成别人的收款地址）
    if (!_tapped('mosaic.copy')) return false;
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

  /// 把异步的结果交给脚本那边的 Promise
  void _settle(Object? id, bool ok, String value) => _run(
    '__mosaic.settle(${jsonEncode(id)}, $ok, ${jsonEncode(value)})',
    source: 'mosaic',
  );

  /// 做一件异步的事，结果转成 JSON 交给脚本；[_Refused] 的原因交给脚本，别的错误只说「失败」
  Future<void> _answer(Object? id, Future<Object?> Function() action) async {
    // 先让出去：脚本那边的 Promise 还没建好
    await null;
    try {
      _settle(id, true, jsonEncode(await action()));
    } on _Refused catch (e) {
      _settle(id, false, e.message);
    } on Object catch (e, s) {
      log.warning('插件的请求失败', e, s);
      _settle(id, false, _l10n.shell_pluginReadFailed);
    }
  }

  void _require(PluginPermission permission, String what) {
    if (!_allowed(permission, what)) {
      throw _Refused(_l10n.shell_pluginNeedsPermission(what, permission.name));
    }
  }

  /// 插件用错了：显示在界面下面（方便写插件的人排查），也交给脚本
  _Refused _refuse(String message) {
    _problem(message);
    return _Refused(message);
  }

  /// `mosaic.notify`：马上弹，或者排到 `at`（毫秒）由系统弹。系统里关掉了通知时返回 false
  Future<Object?> _notify(Map<String, Object?> m) async {
    _require(PluginPermission.notification, 'mosaic.notify');
    final key = _notifyKey(m['key']);
    final title = '${m['title'] ?? ''}'.trim();
    final body = '${m['body'] ?? ''}'.trim();
    if (title.length > maxNotifyTitle || body.length > maxNotifyBody) {
      throw _refuse(
        _l10n.shell_pluginNotifyTooLong(maxNotifyTitle, maxNotifyBody),
      );
    }
    DateTime? at;
    final Object? wanted = m['at'];
    if (wanted is num) {
      final latest = services.now().add(maxNotifyAhead).millisecondsSinceEpoch;
      if (wanted > latest) {
        throw _refuse(_l10n.shell_pluginNotifyTooFar(maxNotifyAhead.inDays));
      }
      // 过去的时间（甚至负数）就是马上弹
      at = DateTime.fromMillisecondsSinceEpoch(wanted.round().clamp(0, latest));
    }
    final result = await services.notifications.send(
      manifest.id,
      key: key,
      notification: SystemNotification(
        title: title.isEmpty ? manifest.name : title,
        body: body,
        // 通知上一定带插件的名字：插件冒充不了别的 App
        source: manifest.name,
        payload: pluginNotificationPayload(manifest.id),
      ),
      at: at,
    );
    return switch (result) {
      PluginNotifyResult.sent => true,
      PluginNotifyResult.off => false,
      PluginNotifyResult.tooMany => throw _refuse(
        _l10n.shell_pluginNotifyTooMany(PluginNotifications.maxScheduled),
      ),
      PluginNotifyResult.tooFrequent => throw _refuse(
        _l10n.shell_pluginNotifyTooFrequent,
      ),
    };
  }

  Future<Object?> _notifyCancel(Object? key) async {
    _require(PluginPermission.notification, 'mosaic.notify');
    await services.notifications.cancel(manifest.id, _notifyKey(key));
    return null;
  }

  String _notifyKey(Object? key) {
    final k = key is String ? key : '';
    if (k.length > maxNotifyId) {
      throw _refuse(_l10n.shell_pluginNotifyBadId(maxNotifyId));
    }
    return k;
  }

  /// 弹选择框：要权限、要用户刚点过（不能自己弹出来吓人）、一次只能有一个
  Future<PickedPluginFile?> _pick(
    String what, {
    required bool image,
    List<String> types = const [],
  }) async {
    _require(PluginPermission.pickFile, what);
    if (!_tapped(what)) throw _Refused(_l10n.shell_pluginNeedsTap(what));
    if (_picking) throw _Refused(_l10n.shell_pluginPickBusy);
    _picking = true;
    try {
      final file = await services.pickFile(
        title: image
            ? _l10n.shell_pluginPickImageTitle(manifest.name)
            : _l10n.shell_pluginPickFileTitle(manifest.name),
        image: image,
        types: types,
      );
      _lastUserAction = services.now();
      return file;
    } finally {
      _picking = false;
    }
  }

  static final RegExp _extension = RegExp(r'^[a-z0-9]{1,10}$');

  Future<Object?> _pickFile(Object? types) async {
    final file = await _pick(
      'mosaic.pickFile',
      image: false,
      types: [
        if (types is List<Object?>)
          for (final t in types)
            if ('$t'.toLowerCase().replaceFirst('.', '') case final ext
                when _extension.hasMatch(ext))
              ext,
      ],
    );
    if (file == null) return null;
    final id = _nextPicked++;
    _picked[id] = file;
    if (_picked.length > _maxPicked) _picked.remove(_picked.keys.first);
    return {'file': id, 'name': file.name, 'size': file.length ?? 0};
  }

  Future<Object?> _readFile(Object? id) async {
    _require(PluginPermission.pickFile, 'mosaic.pickFile');
    final file = _picked[id];
    if (file == null) throw _Refused(_l10n.shell_pluginFileGone);
    final bytes = await _bytes(
      file,
      maxTextBytes,
      _l10n.shell_pluginTextTooBig,
    );
    if (looksBinary(bytes)) throw _Refused(_l10n.shell_pluginNotText);
    return decodeTextBytes(bytes);
  }

  Future<Object?> _pickImage() async {
    _require(PluginPermission.pickFile, 'mosaic.images');
    if ((await images.list()).length >= PluginImages.maxCount) {
      throw _Refused(_l10n.shell_pluginTooManyImages(PluginImages.maxCount));
    }
    final file = await _pick('mosaic.images', image: true);
    if (file == null) return null;
    final bytes = await _bytes(
      file,
      maxImageBytes,
      _l10n.shell_pluginImageTooBig,
    );
    // 选的时候插件可能已经关掉了：别留下没人要的图片
    if (!isRunning) return null;
    try {
      return await images.add(bytes);
    } on FormatException {
      throw _Refused(_l10n.shell_pluginNotImage);
    }
  }

  /// 先看大小再读；系统没说大小时，读完再看一次
  Future<Uint8List> _bytes(
    PickedPluginFile file,
    int max,
    String tooBig,
  ) async {
    if ((file.length ?? 0) > max) throw _Refused(tooBig);
    final bytes = await file.read();
    if (bytes.length > max) throw _Refused(tooBig);
    return bytes;
  }

  Future<void> _fetch(Object? id, String url) async {
    void settle(bool ok, String value) => _settle(id, ok, value);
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

/// 不给做，[message] 交给脚本
class _Refused implements Exception {
  const _Refused(this.message);

  final String message;
}
