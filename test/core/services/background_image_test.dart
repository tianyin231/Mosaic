import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/core/services/app_paths.dart';
import 'package:mosaic/core/services/background_image.dart';

/// 画一张 [w] × [h] 的纯色 PNG
Future<Uint8List> makePng(int w, int h) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawRect(
    ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
    ui.Paint()..color = const ui.Color(0xFF3366CC),
  );
  final image = await recorder.endRecording().toImage(w, h);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}

Future<(int, int)> sizeOf(Uint8List png) async {
  final codec = await ui.instantiateImageCodec(png);
  final image = (await codec.getNextFrame()).image;
  final size = (image.width, image.height);
  image.dispose();
  codec.dispose();
  return size;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;
  late BackgroundImageStore store;

  setUp(() {
    root = Directory.systemTemp.createTempSync('mosaic_bg_');
    store = BackgroundImageStore(AppPaths(root), maxSide: 100);
  });
  tearDown(() => root.deleteSync(recursive: true));

  test('大图按比例缩小到最长边 100（测试里用 100 代替 1600）', () async {
    await store.save(await makePng(400, 100));
    expect(store.exists, isTrue);
    expect(await sizeOf((await store.read())!), (100, 25));
  });

  test('小图不放大', () async {
    await store.save(await makePng(60, 40));
    expect(await sizeOf((await store.read())!), (60, 40));
  });

  test('图片坏了：抛出 FormatException，原来的背景图不受影响', () async {
    await store.save(await makePng(50, 50));
    await expectLater(
      store.save(Uint8List.fromList([1, 2, 3, 4, 5])),
      throwsFormatException,
    );
    expect(await sizeOf((await store.read())!), (50, 50));
  });

  test('删除', () async {
    await store.save(await makePng(10, 10));
    await store.delete();
    expect(store.exists, isFalse);
    expect(await store.read(), isNull);
    await store.delete(); // 没有时再删也不报错
  });
}
