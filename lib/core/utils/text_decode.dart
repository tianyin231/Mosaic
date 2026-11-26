import 'dart:convert';
import 'dart:typed_data';

import 'package:charset/charset.dart';

/// 把文本文件的字节变成文字（音乐的歌词、文件模块的文本预览共用）：
/// 有 BOM 按 BOM（UTF-8 / UTF-16）；否则先按 UTF-8，出现无效字节再按 GBK
/// （老的中文文件很多是 GBK，docs/modules/music.md 第 10 节）。GBK 也对不上的字节换成 �。
///
/// [truncated] 为 true 表示只读了文件的前面一部分：末尾可能截断了半个 UTF-8 字符，先去掉再判断，
/// 免得把 UTF-8 文件误认成 GBK。
String decodeTextBytes(Uint8List bytes, {bool truncated = false}) {
  if (bytes.length >= 3 &&
      bytes[0] == 0xEF &&
      bytes[1] == 0xBB &&
      bytes[2] == 0xBF) {
    return utf8.decode(bytes.sublist(3), allowMalformed: true);
  }
  if (bytes.length >= 2 && bytes[0] == 0xFF && bytes[1] == 0xFE) {
    return _utf16(bytes.sublist(2), littleEndian: true);
  }
  if (bytes.length >= 2 && bytes[0] == 0xFE && bytes[1] == 0xFF) {
    return _utf16(bytes.sublist(2), littleEndian: false);
  }
  final body = truncated ? _trimPartialUtf8(bytes) : bytes;
  try {
    return utf8.decode(body);
  } on FormatException {
    return gbk.decode(bytes, allowMalformed: true);
  }
}

/// 看起来是不是二进制文件（不能当文本显示）：前 8 KB 里有 0 字节。
/// UTF-16 的文本也有 0 字节，但它开头有 BOM，先排除
bool looksBinary(Uint8List bytes) {
  if (bytes.length >= 2 &&
      ((bytes[0] == 0xFF && bytes[1] == 0xFE) ||
          (bytes[0] == 0xFE && bytes[1] == 0xFF))) {
    return false;
  }
  final n = bytes.length < 8192 ? bytes.length : 8192;
  for (var i = 0; i < n; i++) {
    if (bytes[i] == 0) return true;
  }
  return false;
}

/// 去掉末尾不完整的 UTF-8 字符（最多 3 个字节）
Uint8List _trimPartialUtf8(Uint8List b) {
  var i = b.length - 1;
  var back = 0;
  // 往回找最后一个字符的开头字节（不是 10xxxxxx 的那个）
  while (i >= 0 && back < 4 && (b[i] & 0xC0) == 0x80) {
    i--;
    back++;
  }
  if (i < 0) return b;
  final lead = b[i];
  final need = lead >= 0xF0
      ? 4
      : lead >= 0xE0
      ? 3
      : lead >= 0xC0
      ? 2
      : 1;
  return need > back + 1 ? Uint8List.sublistView(b, 0, i) : b;
}

String _utf16(Uint8List b, {required bool littleEndian}) {
  final units = <int>[
    for (var i = 0; i + 1 < b.length; i += 2)
      littleEndian ? b[i] | b[i + 1] << 8 : b[i] << 8 | b[i + 1],
  ];
  return String.fromCharCodes(units);
}
