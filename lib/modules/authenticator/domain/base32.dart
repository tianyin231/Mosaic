import 'dart:typed_data';

import 'package:mosaic/modules/authenticator/domain/otp_problem.dart';

const String _alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';

/// 2FA 密钥的最短字节数（16 个 Base32 字符）。和栖钥一样。
const int minSecretBytes = 10;

final RegExp _spacesAndDashes = RegExp(r'[\s-]');
final RegExp _trailingPadding = RegExp(r'=+$');
final RegExp _base32Chars = RegExp(r'^[A-Z2-7]+$');

/// 把用户粘贴的密钥变成规范的样子：大写，去掉空格、横线和末尾的 `=`。
///
/// 网站给的密钥常常是 `jbsw y3dp ehpk 3pxp` 这种分组小写的样子。
String normalizeBase32(String input) => input
    .toUpperCase()
    .replaceAll(_spacesAndDashes, '')
    .replaceAll(_trailingPadding, '');

/// 把 2FA 密钥（Base32）解成字节。规则和栖钥 `core.mjs` 的 `decodeBase32` 一样，
/// 不对的抛 [OtpFormatException]：
/// - 先 [normalizeBase32]，空的、有别的字符的不行
/// - 长度除以 8 余 1、3、6 的不可能是 Base32
/// - 最后一个字符多出来的几位必须是 0（不是的话多半是最后一位抄错了）
/// - 至少 [minSecretBytes] 字节
Uint8List decodeBase32Secret(String input) {
  final s = normalizeBase32(input);
  if (s.isEmpty) throw const OtpFormatException(OtpProblem.secretEmpty);
  if (!_base32Chars.hasMatch(s)) {
    throw const OtpFormatException(OtpProblem.secretInvalidChars);
  }
  if (!const [0, 2, 4, 5, 7].contains(s.length % 8)) {
    throw const OtpFormatException(OtpProblem.secretBadLength);
  }
  var bits = 0;
  var buffer = 0;
  final bytes = <int>[];
  for (final unit in s.codeUnits) {
    buffer =
        ((buffer << 5) | _alphabet.indexOf(String.fromCharCode(unit))) &
        0xFFF; // 最多留 12 位就够了，免得越来越大
    bits += 5;
    if (bits >= 8) {
      bits -= 8;
      bytes.add((buffer >> bits) & 0xFF);
    }
  }
  if (bits > 0 && (buffer & ((1 << bits) - 1)) != 0) {
    throw const OtpFormatException(OtpProblem.secretBadEnding);
  }
  if (bytes.length < minSecretBytes) {
    throw const OtpFormatException(OtpProblem.secretTooShort);
  }
  return Uint8List.fromList(bytes);
}

/// 把字节编成 Base32（大写、不补 `=`）。生成新密钥、测试时用。
String encodeBase32(List<int> bytes) {
  final out = StringBuffer();
  var bits = 0;
  var buffer = 0;
  for (final byte in bytes) {
    buffer = ((buffer << 8) | byte) & 0xFFFF;
    bits += 8;
    while (bits >= 5) {
      bits -= 5;
      out.write(_alphabet[(buffer >> bits) & 31]);
    }
  }
  if (bits > 0) out.write(_alphabet[(buffer << (5 - bits)) & 31]);
  return out.toString();
}
