import 'dart:convert';
import 'dart:typed_data';

import 'package:charset/charset.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/core/utils/text_decode.dart';

Uint8List b(List<int> x) => Uint8List.fromList(x);

void main() {
  const text = '[00:01.00]晚风停靠';

  test('编码：UTF-8、带 BOM、GBK、UTF-16', () {
    expect(decodeTextBytes(b(utf8.encode(text))), text);
    expect(decodeTextBytes(b([0xEF, 0xBB, 0xBF, ...utf8.encode(text)])), text);
    expect(decodeTextBytes(b(gbk.encode(text))), text);
    final le = <int>[0xFF, 0xFE];
    final be = <int>[0xFE, 0xFF];
    for (final u in text.codeUnits) {
      le.addAll([u & 0xFF, u >> 8]);
      be.addAll([u >> 8, u & 0xFF]);
    }
    expect(decodeTextBytes(b(le)), text);
    expect(decodeTextBytes(b(be)), text);
  });

  test('只读了前面一部分：末尾半个 UTF-8 字符不会让它误认成 GBK', () {
    final bytes = utf8.encode('你好世界');
    final cut = b(bytes.sublist(0, bytes.length - 1));
    expect(decodeTextBytes(cut, truncated: true), '你好世');
  });

  test('GBK 也对不上的字节不报错', () {
    expect(() => decodeTextBytes(b([0x81, 0xFF, 0x41])), returnsNormally);
  });

  test('二进制判断', () {
    expect(looksBinary(b([0x89, 0x50, 0x4E, 0x47, 0, 0, 0])), isTrue);
    expect(looksBinary(b(utf8.encode(text))), isFalse);
    expect(looksBinary(b([0xFF, 0xFE, 0x41, 0])), isFalse);
  });
}
