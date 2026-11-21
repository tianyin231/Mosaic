import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/core/services/app_paths.dart';
import 'package:mosaic/core/services/background_image.dart';

import '../../helpers/images.dart';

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

  test('只保留框选的区域，再缩小', () async {
    // 左半边红、右半边蓝，裁右半边
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.drawRect(
      const ui.Rect.fromLTWH(0, 0, 200, 100),
      ui.Paint()..color = const ui.Color(0xFFFF0000),
    );
    canvas.drawRect(
      const ui.Rect.fromLTWH(200, 0, 200, 100),
      ui.Paint()..color = const ui.Color(0xFF0000FF),
    );
    final image = await recorder.endRecording().toImage(400, 100);
    final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!
        .buffer
        .asUint8List();
    image.dispose();

    await store.save(bytes, crop: const ui.Rect.fromLTWH(0.5, 0, 0.5, 1));
    final saved = (await store.read())!;
    // 裁出来是 200 × 100，最长边缩到 100 → 100 × 50
    expect(await sizeOf(saved), (100, 50));
    final codec = await ui.instantiateImageCodec(saved);
    final frame = (await codec.getNextFrame()).image;
    final pixels = (await frame.toByteData())!;
    // 左上角的像素是蓝色（RGBA）
    expect(pixels.getUint8(0), lessThan(20));
    expect(pixels.getUint8(2), greaterThan(230));
    frame.dispose();
    codec.dispose();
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
