import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/core/platform/secure_clipboard.dart';

/// 安全剪贴板的 Dart 这一层（ADR-0023）：到时间把记号交回原生代码，原生那边对得上才清；
/// 再复制一次时，上一次的清除取消。原生代码本身（Windows C++、安卓 Kotlin）只能在真机上试。
///
/// 用 testWidgets 是为了它的假时钟（`tester.pump(时长)` 让计时器走）。
void main() {
  const channel = MethodChannel('mosaic/secure_clipboard');

  group('NativeSecureClipboard', () {
    late List<MethodCall> calls;
    late int nextToken;
    late Object? Function(MethodCall call)? respond;

    setUp(() {
      calls = [];
      nextToken = 100;
      respond = null;
    });

    void mockNative(WidgetTester tester) {
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        final custom = respond;
        if (custom != null) return custom(call);
        return switch (call.method) {
          'copy' => nextToken++,
          'clearIfUnchanged' => true,
          _ => null,
        };
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    }

    Map<Object?, Object?> args(MethodCall call) =>
        call.arguments as Map<Object?, Object?>;

    testWidgets('复制交给原生代码；到时间带着记号去清', (tester) async {
      mockNative(tester);
      final clipboard = NativeSecureClipboard();
      addTearDown(clipboard.dispose);

      expect(
        await clipboard.copy(
          'hunter2',
          clearAfter: const Duration(seconds: 30),
        ),
        isTrue,
      );
      expect(calls.single.method, 'copy');
      expect(args(calls.single), {'text': 'hunter2', 'clear': true});

      await tester.pump(const Duration(seconds: 29));
      expect(calls, hasLength(1));
      await tester.pump(const Duration(seconds: 1));
      expect(calls.map((c) => c.method), ['copy', 'clearIfUnchanged']);
      expect(args(calls.last), {'token': 100});
    });

    testWidgets('不清空：不带清除，到时间也不去清', (tester) async {
      mockNative(tester);
      final clipboard = NativeSecureClipboard();
      addTearDown(clipboard.dispose);

      await clipboard.copy('hunter2');
      expect(args(calls.single), {'text': 'hunter2', 'clear': false});
      await tester.pump(const Duration(minutes: 5));
      expect(calls, hasLength(1));
    });

    testWidgets('再复制一次：上一次的清除取消，只按新的时间清新的这条', (tester) async {
      mockNative(tester);
      final clipboard = NativeSecureClipboard();
      addTearDown(clipboard.dispose);

      await clipboard.copy('first', clearAfter: const Duration(seconds: 30));
      await tester.pump(const Duration(seconds: 20));
      await clipboard.copy('second', clearAfter: const Duration(seconds: 30));

      await tester.pump(const Duration(seconds: 15)); // 第一次的 30 秒过了
      expect(calls.map((c) => c.method), ['copy', 'copy']);
      await tester.pump(const Duration(seconds: 15));
      expect(calls.map((c) => c.method), ['copy', 'copy', 'clearIfUnchanged']);
      expect(args(calls.last), {'token': 101});

      // 后一次不清空：前一次的清除也取消
      await clipboard.copy('third', clearAfter: const Duration(seconds: 30));
      await clipboard.copy('fourth');
      await tester.pump(const Duration(minutes: 1));
      expect(calls.where((c) => c.method == 'clearIfUnchanged'), hasLength(1));
    });

    testWidgets('安卓的记号是字符串：原样交回去', (tester) async {
      mockNative(tester);
      respond = (call) => call.method == 'copy' ? 'a-token' : false;
      final clipboard = NativeSecureClipboard();
      addTearDown(clipboard.dispose);

      await clipboard.copy('hunter2', clearAfter: const Duration(seconds: 30));
      await tester.pump(const Duration(seconds: 30));
      expect(args(calls.last), {'token': 'a-token'});
    });

    testWidgets('原生那边复制不上：返回 false，不去清', (tester) async {
      mockNative(tester);
      respond = (call) => throw PlatformException(code: 'unavailable');
      final clipboard = NativeSecureClipboard();
      addTearDown(clipboard.dispose);

      expect(
        await clipboard.copy(
          'hunter2',
          clearAfter: const Duration(seconds: 30),
        ),
        isFalse,
      );
      await tester.pump(const Duration(seconds: 30));
      expect(calls.map((c) => c.method), ['copy']);
    });

    testWidgets('原生代码没编进来：退回普通剪贴板', (tester) async {
      // 没有原生代码时通道报 MissingPluginException（不能真的不 mock：
      // 那样消息会发到测试引擎，回复不在假时钟里，一直等不到）
      mockNative(tester);
      respond = (call) => throw MissingPluginException();
      String? plain;
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          plain = (call.arguments as Map<Object?, Object?>)['text'] as String?;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      final clipboard = NativeSecureClipboard();
      addTearDown(clipboard.dispose);

      expect(await clipboard.copy('hunter2'), isTrue);
      expect(plain, 'hunter2');
    });
  });

  group('PlainSecureClipboard', () {
    late String? board;

    void mockPlatform(WidgetTester tester) {
      board = null;
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        switch (call.method) {
          case 'Clipboard.setData':
            board =
                (call.arguments as Map<Object?, Object?>)['text'] as String?;
          case 'Clipboard.getData':
            return {'text': board};
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
    }

    testWidgets('到时间还是这一条才清', (tester) async {
      mockPlatform(tester);
      final clipboard = PlainSecureClipboard();
      addTearDown(clipboard.dispose);

      await clipboard.copy('hunter2', clearAfter: const Duration(seconds: 30));
      expect(board, 'hunter2');
      await tester.pump(const Duration(seconds: 30));
      expect(board, '');
    });

    testWidgets('中间复制了别的：不动', (tester) async {
      mockPlatform(tester);
      final clipboard = PlainSecureClipboard();
      addTearDown(clipboard.dispose);

      await clipboard.copy('hunter2', clearAfter: const Duration(seconds: 30));
      board = '别的程序复制的';
      await tester.pump(const Duration(seconds: 30));
      expect(board, '别的程序复制的');
    });
  });
}
