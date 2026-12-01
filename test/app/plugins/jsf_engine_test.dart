import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/app/plugins/engine/js_engine.dart';
import 'package:mosaic/app/plugins/engine/jsf_engine.dart';

import '../../helpers/js_engine.dart';

void main() {
  late List<JsFailure> failures;
  late List<String> messages;
  late List<String> console;
  late JsfEngine engine;
  String? reply;

  setUp(() {
    failures = [];
    messages = [];
    console = [];
    reply = null;
    if (skipWithoutJsEngine != null) return;
    engine = JsfEngine(
      onMessage: (m) {
        messages.add(m);
        return reply;
      },
      onFailure: failures.add,
      onConsole: console.add,
    );
    addTearDown(engine.dispose);
  });

  JsFailure failing(String code) {
    try {
      engine.run(code, source: 'main.js');
    } on JsFailure catch (e) {
      return e;
    }
    fail('应该出错');
  }

  /// 引擎出过事以后还能不能用
  void stillWorks() {
    messages.clear();
    engine.run('__mosaicSend("ok")', source: 'main.js');
    expect(messages, ['ok']);
  }

  group('正常', () {
    test('能发消息、拿到回答', () {
      reply = '你好';
      engine.run('__mosaicSend("回答是 " + __mosaicSend("问"))', source: 'main.js');
      expect(messages, ['问', '回答是 你好']);
    });

    test('没有回答是 null', () {
      engine.run(
        'if (__mosaicSend("x") !== null) throw new Error("不是 null")',
        source: 'main.js',
      );
    });

    test('console.log 能收到', () async {
      engine.run('console.log("a", 1)', source: 'main.js');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(console, ['a 1']);
    });

    test('没写进接口的全局对象都没有', () {
      for (final name in [
        'fetch',
        'XMLHttpRequest',
        'WebSocket',
        'Worker',
        'require',
        'setTimeout',
        'setInterval',
        'AbortSignal',
        'URL',
      ]) {
        engine.run(
          'if (typeof $name !== "undefined") throw new Error("$name")',
          source: 'main.js',
        );
      }
    });

    test('释放以后再运行什么也不做', () {
      engine
        ..dispose()
        ..run('__mosaicSend("x")', source: 'main.js')
        ..dispose();
      expect(messages, isEmpty);
    });
  }, skip: skipWithoutJsEngine);

  group('脚本错误', () {
    test('带上文件名和行号', () {
      final e = failing('let a = 1;\nnull.x;');
      expect(e.kind, JsFailureKind.script);
      expect(e.fatal, isFalse);
      expect(e.message, contains("cannot read property 'x' of null"));
      expect(e.message, contains('main.js:2'));
      stillWorks();
    });

    test('语法错误、抛出的不是 Error', () {
      expect(failing('let = ;').message, contains('SyntaxError'));
      expect(failing('throw "abc"').message, contains('abc'));
    });

    test('无限递归：报错，位置只留前几行', () {
      final e = failing('function f() { f(); } f();');
      expect(e.kind, JsFailureKind.script);
      expect(e.message, contains('stack overflow'));
      expect(e.message.split('\n').length, lessThan(8));
      stillWorks();
    });

    test('Promise 里没接住的错误', () async {
      engine.run(
        'Promise.resolve().then(() => { throw new Error("晚了") })',
        source: 'main.js',
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(failures.single.kind, JsFailureKind.script);
      expect(failures.single.message, contains('晚了'));
    });
  }, skip: skipWithoutJsEngine);

  group('卡死的保护', () {
    final limit = JsLimits.timeout + const Duration(milliseconds: 800);

    for (final (name, code) in [
      ('死循环', 'while (true) {}'),
      ('接住错误继续循环', 'for (;;) { try { while (true) {} } catch (e) {} }'),
      (
        'finally 里继续循环',
        '(() => { try { while (true) {} } finally { while (true) {} } })()',
      ),
      ('回溯爆炸的正则', '/(a+)+b/.test("${'a' * 50}")'),
    ]) {
      test('$name：到时间打断', () {
        final sw = Stopwatch()..start();
        final e = failing(code);
        expect(e.kind, JsFailureKind.hung);
        expect(e.fatal, isTrue);
        expect(sw.elapsed, lessThan(limit));
        stillWorks();
      });
    }

    test('稍后执行的代码里死循环', () async {
      engine.run(
        'Promise.resolve().then(() => { while (true) {} })',
        source: 'main.js',
      );
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(failures.single.kind, JsFailureKind.hung);
    });

    test('没完没了的 Promise 不会卡住 Dart 这边', () async {
      engine.run(
        'function f() { Promise.resolve().then(f); } f();',
        source: 'main.js',
      );
      final sw = Stopwatch()..start();
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(sw.elapsed, lessThan(const Duration(seconds: 1)));
    });

    test('内存一直涨：到上限停下', () {
      final e = failing(
        'const a = []; while (true) a.push(new Array(1000).fill(1));',
      );
      expect(e.kind, JsFailureKind.memory);
      expect(e.fatal, isTrue);
    });
  }, skip: skipWithoutJsEngine);
}
