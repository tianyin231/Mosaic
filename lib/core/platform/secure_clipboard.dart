import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/log/log.dart';
import 'package:mosaic/core/platform/platform_info.dart';

/// 放敏感内容（密码、验证码）的剪贴板（ADR-0023）。
///
/// - Windows：带上系统认的几种标记，不进剪贴板历史（Win+V）、不同步到云剪贴板，
///   剪贴板管理软件也会跳过（`windows/runner/secure_clipboard.cpp`）
/// - 安卓：标成敏感内容，系统的预览和输入法的剪贴板不显示、不记录
///   （`android/.../SecureClipboard.kt`）
/// - 其他系统（苹果到 Phase 7 再做；AI 端的 Linux）：普通剪贴板
///
/// [copy] 给了 `clearAfter` 时，到时间**剪贴板里还是这一条才清掉**，用户后来复制的别的东西不动。
/// 安卓 10 起 App 在后台读不到剪贴板，到时间时如果在后台，等回到 Mosaic 再查再清（用户选的）。
abstract interface class SecureClipboard {
  /// 复制 [text]。复制不上（剪贴板被别的程序占着）返回 false，已经记了日志（不带内容）
  Future<bool> copy(String text, {Duration? clearAfter});

  /// 取消还没到点的清除（App 退出时）
  void dispose();
}

/// 平时按系统选；测试里换成假的
final secureClipboardProvider = Provider<SecureClipboard>((ref) {
  final SecureClipboard clipboard =
      PlatformInfo.isWindows || PlatformInfo.isAndroid
      ? NativeSecureClipboard()
      : PlainSecureClipboard();
  ref.onDispose(clipboard.dispose);
  return clipboard;
});

/// Windows、安卓：通过 `mosaic/secure_clipboard` 通道交给原生代码。
///
/// `copy` 返回一个记号（Windows 是剪贴板的改动编号，安卓是随机字符串），
/// 到时间把记号交回去，原生那边对得上（中间没人复制过别的）才清。
class NativeSecureClipboard implements SecureClipboard {
  NativeSecureClipboard({
    this._channel = const MethodChannel('mosaic/secure_clipboard'),
  });

  final MethodChannel _channel;
  final _log = appLogger('secure_clipboard');
  Timer? _timer;

  @override
  Future<bool> copy(String text, {Duration? clearAfter}) async {
    _timer?.cancel();
    _timer = null;
    final Object? token;
    try {
      token = await _channel.invokeMethod<Object?>('copy', {
        'text': text,
        'clear': clearAfter != null,
      });
    } on MissingPluginException {
      // 原生代码没编进来（不该发生）：退回普通剪贴板，至少能用
      _log.warning('没有安全剪贴板的原生代码，改用普通剪贴板');
      await Clipboard.setData(ClipboardData(text: text));
      return true;
    } on PlatformException catch (e) {
      _log.warning('复制失败：${e.code}');
      return false;
    }
    if (clearAfter != null) {
      _timer = Timer(clearAfter, () => unawaited(_clear(token)));
    }
    return true;
  }

  Future<void> _clear(Object? token) async {
    try {
      await _channel.invokeMethod<bool>('clearIfUnchanged', {'token': token});
    } on PlatformException catch (e) {
      _log.warning('清剪贴板失败：${e.code}');
    }
  }

  @override
  void dispose() => _timer?.cancel();
}

/// 没有原生实现的系统：普通剪贴板（会进系统的剪贴板历史）。
/// 到时间读一下剪贴板，还是这一条才清掉。
class PlainSecureClipboard implements SecureClipboard {
  Timer? _timer;

  @override
  Future<bool> copy(String text, {Duration? clearAfter}) async {
    _timer?.cancel();
    _timer = null;
    await Clipboard.setData(ClipboardData(text: text));
    if (clearAfter != null) {
      _timer = Timer(clearAfter, () => unawaited(_clearIfStill(text)));
    }
    return true;
  }

  Future<void> _clearIfStill(String text) async {
    final now = await Clipboard.getData(Clipboard.kTextPlain);
    if (now?.text == text) {
      await Clipboard.setData(const ClipboardData(text: ''));
    }
  }

  @override
  void dispose() => _timer?.cancel();
}
