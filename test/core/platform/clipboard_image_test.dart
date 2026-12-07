import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/core/platform/clipboard_image.dart';

/// 读剪贴板图片的 Dart 这一层（ADR-0024）：原生代码给什么就交出什么。
/// 原生代码本身（`windows/runner/clipboard_image.cpp`）只能在 Windows 上试
void main() {
  const channel = MethodChannel('mosaic/clipboard_image');

  void mockNative(WidgetTester tester, Future<Object?> Function() respond) {
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'readDib');
      return respond();
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  }

  testWidgets('有图片：原样交出位图；没有图片：null', (tester) async {
    final dib = Uint8List.fromList([1, 2, 3, 4]);
    mockNative(tester, () async => dib);
    expect(await NativeClipboardImage().readDib(), dib);

    mockNative(tester, () async => null);
    expect(await NativeClipboardImage().readDib(), isNull);
  });

  testWidgets('打不开剪贴板：ClipboardImageException；原生代码没编进来：当成没有图片', (tester) async {
    mockNative(
      tester,
      () async => throw PlatformException(code: 'unavailable'),
    );
    await expectLater(
      NativeClipboardImage().readDib(),
      throwsA(isA<ClipboardImageException>()),
    );

    mockNative(tester, () async => throw MissingPluginException());
    expect(await NativeClipboardImage().readDib(), isNull);
  });

  test('别的系统：不支持，读到的总是 null', () async {
    const unsupported = UnsupportedClipboardImage();
    expect(unsupported.supported, isFalse);
    expect(await unsupported.readDib(), isNull);
  });
}
