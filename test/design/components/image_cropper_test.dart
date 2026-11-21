import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/design/components/image_cropper.dart';

import '../../helpers/theme_harness.dart';

void main() {
  late ui.Image image;
  setUp(() {
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawRect(
      const Rect.fromLTWH(0, 0, 400, 200),
      Paint()..color = const Color(0xFF336699),
    );
    image = recorder.endRecording().toImageSync(400, 200);
  });
  tearDown(() => image.dispose());

  /// 400 × 200 的图放进 400 × 200 的框里，显示比例正好 1:1
  Future<List<Rect>> pump(WidgetTester tester, {double aspect = 1}) async {
    final changes = <Rect>[];
    await pumpThemed(
      tester,
      SizedBox(
        width: 400,
        height: 200,
        child: AppImageCropper(
          image: image,
          aspectRatio: aspect,
          onChanged: changes.add,
        ),
      ),
    );
    return changes;
  }

  Rect onScreen(WidgetTester tester, Rect relative) {
    final origin = tester.getTopLeft(find.byType(AppImageCropper));
    return Rect.fromLTWH(
      origin.dx + relative.left * 400,
      origin.dy + relative.top * 200,
      relative.width * 400,
      relative.height * 200,
    );
  }

  test('一开始是居中、尽量大的区域', () {
    // 400 × 200 的图，框是正方形：200 × 200，居中
    expect(
      AppImageCropper.largestCentered(const Size(400, 200), 1),
      const Rect.fromLTWH(0.25, 0, 0.5, 1),
    );
    // 框比图还扁：宽占满
    expect(
      AppImageCropper.largestCentered(const Size(400, 200), 4),
      const Rect.fromLTWH(0, 0.25, 1, 0.5),
    );
  });

  testWidgets('拖框里面：移动，不会拖出图片', (tester) async {
    final changes = await pump(tester);
    final start = onScreen(tester, const Rect.fromLTWH(0.25, 0, 0.5, 1));
    await tester.dragFrom(start.center, const Offset(60, 0));
    await tester.pump();
    expect(changes.last.left, closeTo(0.25 + 60 / 400, 0.02));
    // 再往右拖很远：停在右边缘
    await tester.dragFrom(
      start.center + const Offset(60, 0),
      const Offset(500, 0),
    );
    await tester.pump();
    expect(changes.last.right, closeTo(1, 1e-9));
    expect(changes.last.width, closeTo(0.5, 1e-9));
  });

  testWidgets('拖右下角：变小并保持比例，左上角不动', (tester) async {
    final changes = await pump(tester);
    final start = onScreen(tester, const Rect.fromLTWH(0.25, 0, 0.5, 1));
    await tester.dragFrom(
      start.bottomRight - const Offset(2, 2),
      const Offset(-100, -100),
    );
    await tester.pump();
    final r = changes.last;
    expect(r.left, closeTo(0.25, 1e-9));
    expect(r.top, closeTo(0, 1e-9));
    // 像素宽高比还是 1：宽 × 400 == 高 × 200
    expect(r.width * 400, closeTo(r.height * 200, 0.5));
    expect(r.width, lessThan(0.5));
  });

  testWidgets('键盘方向键移动', (tester) async {
    final changes = await pump(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(changes.last.left, closeTo(0.24, 1e-9));
  });
}
