import 'dart:convert';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:zxing2/qrcode.dart';

/// 从图片里认二维码（ADR-0024）：纯 Dart 的 zxing2，不联网、不用谷歌的组件。
///
/// 图片先变成灰度（[GrayImage]），再交给 [readQrCode]。一张 4K 截图要几十毫秒，
/// 所以 [readQrFromImageFile]、[readQrFromDib]、[readQrFromLuminance]（相机）都放到后台 isolate 里算。
///
/// **认出来的文字可能是密钥**（验证码的二维码）：调用方不要记进日志。

/// 灰度图：每个像素一个字节（0 黑、255 白），一行一行连着放，没有补位
class GrayImage {
  GrayImage(this.width, this.height, this.pixels)
    : assert(pixels.length >= width * height);

  /// 引擎解出来的像素（`ui.ImageByteFormat.rawRgba`：RGBA，**透明度已经乘进颜色里**）。
  /// 透明的地方当成白底（导出的二维码 PNG 常常是透明底）
  factory GrayImage.fromPremultipliedRgba(
    Uint8List rgba,
    int width,
    int height,
  ) {
    final out = Uint8List(width * height);
    for (var i = 0, p = 0; i < out.length; i++, p += 4) {
      // 叠在白底上：颜色 + (255 - 透明度)；亮度照 zxing 的 (R + 2G + B) / 4
      final white = 255 - rgba[p + 3];
      final r = rgba[p] + white;
      final g = rgba[p + 1] + white;
      final b = rgba[p + 2] + white;
      out[i] = (r + 2 * g + b) >> 2;
    }
    return GrayImage(width, height, out);
  }

  /// Windows 剪贴板里的位图（`CF_DIB`：`BITMAPINFOHEADER` 或更新的头 + 像素，没有文件头）。
  /// 支持截图常见的 24 位、32 位（`BI_RGB`、`BI_BITFIELDS`）；透明度不管（截图里常常是 0）。
  /// 别的（8 位调色板、压缩的……）或者数据不完整抛 [FormatException]
  factory GrayImage.fromDib(Uint8List dib) {
    final data = ByteData.sublistView(dib);
    if (dib.length < 40) throw const FormatException('DIB 头不完整');
    final headerSize = data.getUint32(0, Endian.little);
    final width = data.getInt32(4, Endian.little);
    final rawHeight = data.getInt32(8, Endian.little);
    final bitCount = data.getUint16(14, Endian.little);
    final compression = data.getUint32(16, Endian.little);
    final colorsUsed = data.getUint32(32, Endian.little);
    final height = rawHeight.abs();
    if (headerSize < 40 || headerSize > dib.length) {
      throw const FormatException('DIB 头的大小不对');
    }
    if (width <= 0 || height <= 0 || width * height > maxPixels) {
      throw const FormatException('DIB 的尺寸不对');
    }
    const biRgb = 0, biBitfields = 3, biAlphaBitfields = 6;
    if (!(bitCount == 24 && compression == biRgb) &&
        !(bitCount == 32 &&
            (compression == biRgb ||
                compression == biBitfields ||
                compression == biAlphaBitfields))) {
      throw const FormatException('不支持的 DIB 格式');
    }

    // 颜色的掩码：BI_RGB 是 BGRX；BITFIELDS 的掩码在头里（新的头）或者紧跟着头（老的 40 字节头）
    var maskOffset = headerSize;
    var masks = const [0x00ff0000, 0x0000ff00, 0x000000ff];
    var pixelOffset = headerSize + colorsUsed * 4;
    if (compression != biRgb) {
      if (headerSize >= 52) {
        maskOffset = 40;
      } else {
        pixelOffset += compression == biBitfields ? 12 : 16;
      }
      if (maskOffset + 12 > dib.length) {
        throw const FormatException('DIB 的颜色掩码不完整');
      }
      masks = [
        for (var i = 0; i < 3; i++)
          data.getUint32(maskOffset + i * 4, Endian.little),
      ];
    }
    final stride = ((width * bitCount + 31) ~/ 32) * 4;
    if (pixelOffset + stride * height > dib.length) {
      throw const FormatException('DIB 的像素不完整');
    }

    // 每个掩码：右移几位、取出来后最大是多少（换算到 0–255）
    final shifts = [for (final m in masks) _lowestBit(m)];
    final maxima = [
      for (var i = 0; i < 3; i++) masks[i] == 0 ? 1 : masks[i] >> shifts[i],
    ];
    final out = Uint8List(width * height);
    final bytesPerPixel = bitCount ~/ 8;
    // 高度是正的：最下面一行在前
    final bottomUp = rawHeight > 0;
    for (var y = 0; y < height; y++) {
      final row = pixelOffset + (bottomUp ? height - 1 - y : y) * stride;
      for (var x = 0; x < width; x++) {
        final p = row + x * bytesPerPixel;
        int r, g, b;
        // 32 位的 BI_RGB 是 BGRX，正好是默认的掩码，和 BITFIELDS 走同一条路
        if (bitCount == 24) {
          b = dib[p];
          g = dib[p + 1];
          r = dib[p + 2];
        } else {
          final v = data.getUint32(p, Endian.little);
          r = ((v & masks[0]) >> shifts[0]) * 255 ~/ maxima[0];
          g = ((v & masks[1]) >> shifts[1]) * 255 ~/ maxima[1];
          b = ((v & masks[2]) >> shifts[2]) * 255 ~/ maxima[2];
        }
        out[y * width + x] = (r + 2 * g + b) >> 2;
      }
    }
    return GrayImage(width, height, out);
  }

  /// 相机一帧的亮度（YUV 的 Y 平面，P6-7b）：一行占 [rowStride] 个字节（可能比宽度多出补位），
  /// 最后一行可以不带补位。尺寸不对、数据不够抛 [FormatException]
  factory GrayImage.fromLuminance(
    Uint8List plane,
    int width,
    int height,
    int rowStride,
  ) {
    if (width <= 0 || height <= 0 || rowStride < width) {
      throw const FormatException('亮度数据的尺寸不对');
    }
    if (plane.length < rowStride * (height - 1) + width) {
      throw const FormatException('亮度数据不完整');
    }
    final out = Uint8List(width * height);
    for (var y = 0; y < height; y++) {
      out.setRange(y * width, (y + 1) * width, plane, y * rowStride);
    }
    return GrayImage(width, height, out);
  }

  /// 再大的图（超过约 5000 万像素）多半不是截图、二维码照片，不读，免得吃掉几百 MB 内存
  static const maxPixels = 50 * 1000 * 1000;

  final int width;
  final int height;
  final Uint8List pixels;

  static int _lowestBit(int mask) {
    if (mask == 0) return 0;
    var shift = 0;
    while ((mask >> shift) & 1 == 0) {
      shift++;
    }
    return shift;
  }
}

/// 在 [image] 里找一个二维码，返回里面的文字；没找到（或者认不全）返回 null。
///
/// 先按常规找（局部二值化），不行再整体二值化、再反色（深色底上的浅色二维码）。
/// 纯计算、同步，大图要几十毫秒：在界面上用时放进 `Isolate.run`
String? readQrCode(GrayImage image) {
  final source = _GraySource(image);
  final attempts = <BinaryBitmap Function()>[
    () => BinaryBitmap(HybridBinarizer(source)),
    () => BinaryBitmap(GlobalHistogramBinarizer(source)),
    () => BinaryBitmap(HybridBinarizer(source.invert())),
  ];
  for (final bitmap in attempts) {
    try {
      final hints = DecodeHints()..put(DecodeHintType.tryHarder);
      return _repairText(QRCodeReader().decode(bitmap(), hints: hints));
    } on ReaderException {
      continue;
    }
  }
  return null;
}

/// zxing2 0.2.4 的毛病：二维码里「字节模式」的内容，它拿**有符号**的字节去解码，
/// 0x80 以上的每个字节都变成一个 U+FFFD（中文全成了 �，带不带 UTF-8 标记都一样）。
/// 原始的字节段在结果的 `byteSegments` 里：按顺序把这些字节放回 � 的位置，再按 UTF-8 解
/// （不是 UTF-8 时按 Latin-1）。对不上（个数不一样）就原样返回
String _repairText(Result result) {
  final text = result.text;
  if (!text.contains('\uFFFD')) return text;
  final segments = result.resultMetadata[ResultMetadataType.byteSegments];
  if (segments is! List) return text;
  final high = <int>[
    for (final segment in segments)
      if (segment is Int8List)
        for (final b in segment)
          if (b < 0) b & 0xff,
  ];
  final bytes = <int>[];
  var next = 0;
  for (final rune in text.runes) {
    if (rune == 0xFFFD) {
      if (next >= high.length) return text;
      bytes.add(high[next++]);
    } else if (rune < 0x80) {
      bytes.add(rune);
    } else {
      bytes.addAll(utf8.encode(String.fromCharCode(rune)));
    }
  }
  if (next != high.length) return text;
  try {
    return utf8.decode(bytes);
  } on FormatException {
    return latin1.decode(bytes);
  }
}

/// 编码过的图片文件（PNG、JPEG、BMP、WebP、GIF 的第一帧……）里的二维码。
/// 不是图片、解不开抛 [QrImageException]；没有二维码返回 null
Future<String?> readQrFromImageFile(Uint8List encoded) async {
  final (rgba, width, height) = await _decodeRgba(encoded);
  return Isolate.run(
    () => readQrCode(GrayImage.fromPremultipliedRgba(rgba, width, height)),
  );
}

/// Windows 剪贴板里的位图（[GrayImage.fromDib]）里的二维码。
/// 格式不支持抛 [QrImageException]；没有二维码返回 null
Future<String?> readQrFromDib(Uint8List dib) async {
  try {
    return await Isolate.run(() => readQrCode(GrayImage.fromDib(dib)));
  } on FormatException {
    throw const QrImageException();
  }
}

/// 相机一帧的亮度（[GrayImage.fromLuminance]）里的二维码。
/// 数据不对抛 [QrImageException]；没有二维码返回 null
Future<String?> readQrFromLuminance(
  Uint8List plane,
  int width,
  int height,
  int rowStride,
) async {
  try {
    return await Isolate.run(
      () =>
          readQrCode(GrayImage.fromLuminance(plane, width, height, rowStride)),
    );
  } on FormatException {
    throw const QrImageException();
  }
}

/// 图片读不了：不是图片、格式不支持、坏了
class QrImageException implements Exception {
  const QrImageException();

  @override
  String toString() => 'QrImageException';
}

/// 用引擎解图片（和界面显示图片是同一套解码器）。太大的按比例缩小到 [GrayImage.maxPixels] 以内
Future<(Uint8List, int, int)> _decodeRgba(Uint8List encoded) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(encoded);
  final ui.ImageDescriptor descriptor;
  try {
    descriptor = await ui.ImageDescriptor.encoded(buffer);
  } on Exception {
    buffer.dispose();
    throw const QrImageException();
  }
  try {
    var width = descriptor.width;
    var height = descriptor.height;
    final pixels = width * height;
    if (pixels <= 0) throw const QrImageException();
    if (pixels > GrayImage.maxPixels) {
      final scale = GrayImage.maxPixels / pixels;
      // 面积缩小到 scale：边长缩小到 sqrt(scale)
      final side = math.sqrt(scale);
      width = (width * side).floor();
      height = (height * side).floor();
    }
    final codec = await descriptor.instantiateCodec(
      targetWidth: width,
      targetHeight: height,
    );
    try {
      final frame = await codec.getNextFrame();
      final image = frame.image;
      try {
        final bytes = await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        );
        if (bytes == null) throw const QrImageException();
        return (bytes.buffer.asUint8List(), image.width, image.height);
      } finally {
        image.dispose();
      }
    } on Exception catch (e) {
      if (e is QrImageException) rethrow;
      throw const QrImageException();
    } finally {
      codec.dispose();
    }
  } finally {
    descriptor.dispose();
    buffer.dispose();
  }
}

/// 把 [GrayImage] 交给 zxing2（它要的是有符号的字节）
class _GraySource extends LuminanceSource {
  _GraySource(GrayImage image)
    : _pixels = Int8List.view(
        image.pixels.buffer,
        image.pixels.offsetInBytes,
        image.width * image.height,
      ),
      super(image.width, image.height);

  final Int8List _pixels;

  @override
  Int8List getRow(int y, Int8List? row) {
    final out = row == null || row.length < width ? Int8List(width) : row;
    out.setRange(0, width, _pixels, y * width);
    return out;
  }

  @override
  Int8List getMatrix() => _pixels;
}
