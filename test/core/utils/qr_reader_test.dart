import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/core/utils/qr_reader.dart';

import '../../helpers/qr_images.dart';

const _link =
    'otpauth://totp/GitHub:me%40example.com?secret=JBSWY3DPEHPK3PXP'
    '&issuer=GitHub';

void main() {
  group('readQrCode', () {
    test('认出白底上的二维码（不在正中间也行）', () {
      expect(readQrCode(grayWithQr(_link)), _link);
      expect(
        readQrCode(
          grayWithQr(_link, width: 1920, height: 1080, left: 1400, top: 700),
        ),
        _link,
      );
    });

    test('深色底上的浅色二维码（深色模式的截图）', () {
      expect(readQrCode(grayWithQr(_link, inverted: true)), _link);
    });

    test('中文：带 UTF-8 标记的、没带标记的 UTF-8 字节（有的网站直接放中文）', () {
      const text = 'otpauth://totp/工商银行:我?secret=JBSWY3DPEHPK3PXP&issuer=工商银行';
      expect(readQrCode(grayWithQr(text, utf8Eci: true)), text);
      // 没有标记：把 UTF-8 的字节当成 Latin-1 字符编进去，解的时候要自己猜出是 UTF-8
      final raw = String.fromCharCodes(utf8.encode(text));
      expect(readQrCode(grayWithQr(raw)), text);
      // 不是 UTF-8 的（Latin-1 的 é）：按 Latin-1
      const latin = 'otpauth://totp/Café?secret=JBSWY3DPEHPK3PXP';
      expect(readQrCode(grayWithQr(latin)), latin);
    });

    test('很长的内容（大的二维码）', () {
      final long =
          'otpauth://totp/${'A' * 300}?secret=JBSWY3DPEHPK3PXP&issuer=x';
      expect(readQrCode(grayWithQr(long, width: 800, height: 800)), long);
    });

    test('没有二维码：null', () {
      final blank = Uint8List(200 * 200)..fillRange(0, 200 * 200, 255);
      expect(readQrCode(GrayImage(200, 200, blank)), isNull);
      // 杂乱的图案（固定的伪随机）
      var seed = 7;
      final noise = Uint8List.fromList([
        for (var i = 0; i < 200 * 200; i++)
          (seed = (seed * 1103515245 + 12345) & 0x7fffffff) >> 23 & 0xff,
      ]);
      expect(readQrCode(GrayImage(200, 200, noise)), isNull);
    });
  });

  group('GrayImage.fromPremultipliedRgba', () {
    test('亮度 (R + 2G + B) / 4；透明的地方当白色', () {
      final g = GrayImage.fromPremultipliedRgba(
        Uint8List.fromList([
          0, 0, 0, 255, // 黑
          255, 255, 255, 255, // 白
          0, 0, 0, 0, // 完全透明 → 白
          100, 200, 40, 255, // (100 + 400 + 40) / 4 = 135
          0, 0, 0, 128, // 半透明的黑：叠在白底上是 127
        ]),
        5,
        1,
      );
      expect(g.pixels, [0, 255, 255, 135, 127]);
    });
  });

  group('GrayImage.fromDib（Windows 剪贴板）', () {
    final qr = grayWithQr(_link, width: 251, height: 250, left: 30, top: 20);

    test('32 位 BI_RGB（下面一行在前）、24 位（每行补到 4 字节）、上面一行在前', () {
      for (final dib in [
        dibOf(qr),
        dibOf(qr, bitCount: 24),
        dibOf(qr, topDown: true),
        dibOf(qr, bitCount: 24, topDown: true),
      ]) {
        final g = GrayImage.fromDib(dib);
        expect((g.width, g.height), (251, 250));
        expect(g.pixels, qr.pixels);
        expect(readQrCode(g), _link);
      }
    });

    test('BI_BITFIELDS：掩码紧跟在 40 字节的头后面，或者在 V5 的头里；掩码不是 8 位的也换算', () {
      for (final dib in [
        dibOf(qr, compression: 3),
        dibOf(qr, compression: 3, headerSize: 124),
        // 10 位一色（0x3ff），顺序是 RGB 不是 BGR
        dibOf(
          qr,
          compression: 3,
          masks: const [0x000003ff, 0x000ffc00, 0x3ff00000],
        ),
      ]) {
        final g = GrayImage.fromDib(dib);
        expect(g.pixels, qr.pixels);
      }
    });

    test('不支持的格式、不完整的数据：FormatException', () {
      final good = dibOf(qr);
      Uint8List withBitCount(int bits, {int compression = 0}) {
        final copy = Uint8List.fromList(good);
        final d = ByteData.sublistView(copy);
        d.setUint16(14, bits, Endian.little);
        d.setUint32(16, compression, Endian.little);
        return copy;
      }

      for (final bad in [
        Uint8List(10),
        withBitCount(8),
        withBitCount(16),
        withBitCount(32, compression: 1), // RLE8
        Uint8List.sublistView(good, 0, good.length - 1),
      ]) {
        expect(() => GrayImage.fromDib(bad), throwsFormatException);
      }
    });
  });

  group('GrayImage.fromLuminance（相机的一帧，P6-7b）', () {
    final qr = grayWithQr(_link, width: 300, height: 220, left: 60, top: 30);

    test('每行带补位（最后一行可以不带）、不带补位：都和原图一样，认得出', () async {
      // 一行 320 字节，前 300 是画面
      final plane = Uint8List(320 * 219 + 300)..fillRange(0, 320 * 219, 7);
      for (var y = 0; y < 220; y++) {
        plane.setRange(y * 320, y * 320 + 300, qr.pixels, y * 300);
      }
      expect(GrayImage.fromLuminance(plane, 300, 220, 320).pixels, qr.pixels);
      expect(await readQrFromLuminance(plane, 300, 220, 320), _link);
      expect(
        GrayImage.fromLuminance(qr.pixels, 300, 220, 300).pixels,
        qr.pixels,
      );
    });

    test('数据不够、尺寸不对：FormatException（后台认时是 QrImageException）', () async {
      for (final (length, width, height, stride) in [
        (100, 10, 11, 10), // 少一行
        (100, 10, 10, 9), // 一行比宽度还短
        (100, 0, 10, 10),
      ]) {
        expect(
          () =>
              GrayImage.fromLuminance(Uint8List(length), width, height, stride),
          throwsFormatException,
        );
      }
      await expectLater(
        readQrFromLuminance(Uint8List(10), 10, 10, 10),
        throwsA(isA<QrImageException>()),
      );
    });
  });

  group('图片文件（引擎解码，后台 isolate 里认）', () {
    test('PNG：白底、透明底都认得', () async {
      expect(await readQrFromImageFile(await pngWithQr(_link)), _link);
      expect(
        await readQrFromImageFile(await pngWithQr(_link, transparent: true)),
        _link,
      );
    });

    test('不是图片：QrImageException；剪贴板的 DIB 不支持：QrImageException', () async {
      await expectLater(
        readQrFromImageFile(Uint8List.fromList('hello'.codeUnits)),
        throwsA(isA<QrImageException>()),
      );
      await expectLater(
        readQrFromDib(Uint8List(10)),
        throwsA(isA<QrImageException>()),
      );
      expect(
        await readQrFromDib(dibOf(grayWithQr(_link, width: 300, height: 300))),
        _link,
      );
    });
  });
}
