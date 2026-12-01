import 'package:jsf/jsf.dart';

import 'package:mosaic/app/plugins/engine/js_engine.dart';

/// 用 jsf 包（QuickJS）实现的 [JsEngine]。**只有这个文件 import jsf**。
class JsfEngine implements JsEngine {
  JsfEngine({
    required String? Function(String message) onMessage,
    required void Function(JsFailure failure) onFailure,
    required void Function(String text) onConsole,
  }) {
    _js = JsRuntime(
      options: JsRuntimeOptions(
        timeout: JsLimits.timeout,
        memoryLimitBytes: JsLimits.memoryBytes,
        maxStackSizeBytes: JsLimits.stackBytes,
        // 不给 fetch：jsf 默认就不开联网，插件联网只能走 mosaic.fetch（要检查权限）
        onConsole: (e) => onConsole(e.arguments.join(' ')),
        onUnhandledRejection: (e) => onFailure(_failure(e)),
        onError: (e) => onFailure(_failure(e)),
      ),
    );
    _js.registerFunction(
      '__mosaicSend',
      (args) => onMessage(args.isEmpty ? '' : '${args.first}'),
    );
    // 没写进接口文档的全局对象都去掉：定时器要等 P4-4 开放（那时要管好「插件关掉以后还在跑」）
    run(
      'for (const n of $_hiddenGlobals) delete globalThis[n];',
      source: 'mosaic',
    );
  }

  static const String _hiddenGlobals =
      '["setTimeout","setInterval","clearTimeout","clearInterval",'
      '"queueMicrotask","AbortSignal","AbortController",'
      '"URL","URLSearchParams","TextEncoder","TextDecoder"]';

  late final JsRuntime _js;
  bool _disposed = false;

  @override
  void run(String code, {required String source}) {
    if (_disposed) return;
    try {
      // 结尾加 void 0：不然会把最后一个表达式的值整个转换成 Dart 的，白费力气
      _js.eval('$code\n;void 0;', filename: source);
    } on JsException catch (e) {
      throw _failure(e);
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _js.dispose();
  }

  /// 打断、内存不足在 QuickJS 里是 `InternalError`，jsf 有时放在名字里、有时放在内容里
  static JsFailure _failure(JsException e) {
    final head = e.name == 'Error' ? e.message : '${e.name}: ${e.message}';
    final kind = head.contains('InternalError: interrupted')
        ? JsFailureKind.hung
        : head.contains('InternalError: out of memory')
        ? JsFailureKind.memory
        : JsFailureKind.script;
    return JsFailure(kind, _readable(head, e.stack));
  }

  static const int _maxChars = 400;
  static const int _maxStackLines = 4;

  /// 内容 + 前几层出错位置。无限递归的位置会有几百行，只留前几行
  static String _readable(String head, String? stack) {
    final text = head.length > _maxChars
        ? '${head.substring(0, _maxChars)}…'
        : head;
    final where = (stack ?? '')
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .take(_maxStackLines);
    return [text, ...where].join('\n');
  }
}
