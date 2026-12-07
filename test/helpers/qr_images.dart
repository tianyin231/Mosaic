import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:zxing2/qrcode.dart';

import 'package:mosaic/core/utils/qr_reader.dart';

/// 测试用的二维码图片：用 zxing2 自己的编码器生成格子，画成灰度图、Windows 剪贴板的 DIB、PNG。
/// 测试不用图片文件

/// 二维码的格子：true 是黑的（zxing2 自己的编码器生成，测试不用图片文件）。
/// [utf8Eci]：带上「这是 UTF-8」的标记（ECI）；不带时按 Latin-1 编（每个字符一个字节）
List<List<bool>> qrModules(String text, {bool utf8Eci = false}) {
  final hints = EncodeHints();
  if (utf8Eci) hints.put(EncodeHintType.characterSet, CharacterSetECI.UTF8);
  final m = Encoder.encode(text, ErrorCorrectionLevel.m, hints: hints).matrix!;
  return [
    for (var y = 0; y < m.height; y++)
      [for (var x = 0; x < m.width; x++) m.get(x, y) == 1],
  ];
}

/// 一张 [width]×[height] 的灰度图，二维码画在 ([left], [top])，每格 [scale] 像素
GrayImage grayWithQr(
  String text, {
  int width = 400,
  int height = 300,
  int left = 40,
  int top = 40,
  int scale = 4,
  bool inverted = false,
  bool utf8Eci = false,
}) {
  final dark = inverted ? 255 : 0;
  final light = 255 - dark;
  final px = Uint8List(width * height)..fillRange(0, width * height, light);
  final modules = qrModules(text, utf8Eci: utf8Eci);
  for (var y = 0; y < modules.length; y++) {
    for (var x = 0; x < modules.length; x++) {
      if (!modules[y][x]) continue;
      for (var dy = 0; dy < scale; dy++) {
        for (var dx = 0; dx < scale; dx++) {
          px[(top + y * scale + dy) * width + left + x * scale + dx] = dark;
        }
      }
    }
  }
  return GrayImage(width, height, px);
}

/// 把灰度图写成 Windows 剪贴板的 DIB
Uint8List dibOf(
  GrayImage g, {
  int bitCount = 32,
  bool topDown = false,
  int compression = 0,
  int headerSize = 40,
  List<int> masks = const [0x00ff0000, 0x0000ff00, 0x000000ff],
}) {
  final stride = ((g.width * bitCount + 31) ~/ 32) * 4;
  final masksAfterHeader = compression == 3 && headerSize == 40;
  final pixelOffset = headerSize + (masksAfterHeader ? 12 : 0);
  final out = Uint8List(pixelOffset + stride * g.height);
  final d = ByteData.sublistView(out);
  d.setUint32(0, headerSize, Endian.little);
  d.setInt32(4, g.width, Endian.little);
  d.setInt32(8, topDown ? -g.height : g.height, Endian.little);
  d.setUint16(12, 1, Endian.little);
  d.setUint16(14, bitCount, Endian.little);
  d.setUint32(16, compression, Endian.little);
  if (compression == 3) {
    final at = masksAfterHeader ? headerSize : 40;
    for (var i = 0; i < 3; i++) {
      d.setUint32(at + i * 4, masks[i], Endian.little);
    }
  }
  for (var y = 0; y < g.height; y++) {
    final row = pixelOffset + (topDown ? y : g.height - 1 - y) * stride;
    for (var x = 0; x < g.width; x++) {
      final v = g.pixels[y * g.width + x];
      final p = row + x * (bitCount ~/ 8);
      if (bitCount == 24 || compression == 0) {
        out[p] = v; // B
        out[p + 1] = v; // G
        out[p + 2] = v; // R
      } else {
        var word = 0;
        for (final m in masks) {
          word |= _scaleInto(v, m);
        }
        d.setUint32(p, word, Endian.little);
      }
    }
  }
  return out;
}

int _scaleInto(int v, int mask) {
  var shift = 0;
  while ((mask >> shift) & 1 == 0) {
    shift++;
  }
  final max = mask >> shift;
  return ((v * max) ~/ 255) << shift;
}

/// 用引擎画一张 PNG：白底（或透明底）上的二维码
Future<Uint8List> pngWithQr(String text, {bool transparent = false}) async {
  const scale = 6, margin = 24;
  final modules = qrModules(text);
  final size = modules.length * scale + margin * 2;
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  if (!transparent) {
    canvas.drawRect(
      ui.Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble()),
      ui.Paint()..color = const ui.Color(0xFFFFFFFF),
    );
  }
  final black = ui.Paint()..color = const ui.Color(0xFF000000);
  for (var y = 0; y < modules.length; y++) {
    for (var x = 0; x < modules.length; x++) {
      if (modules[y][x]) {
        canvas.drawRect(
          ui.Rect.fromLTWH(
            (margin + x * scale).toDouble(),
            (margin + y * scale).toDouble(),
            scale.toDouble(),
            scale.toDouble(),
          ),
          black,
        );
      }
    }
  }
  final image = await recorder.endRecording().toImage(size, size);
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return png!.buffer.asUint8List();
}
