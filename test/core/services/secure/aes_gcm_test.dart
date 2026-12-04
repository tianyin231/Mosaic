import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mosaic/core/services/secure/aes_gcm.dart';

String _hex(List<int> bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

List<int> _unhex(String hex) => [
  for (var i = 0; i < hex.length; i += 2)
    int.parse(hex.substring(i, i + 2), radix: 16),
];

void main() {
  final key = List<int>.generate(32, (i) => i);
  final iv = List<int>.generate(12, (i) => i);
  const text = 'Mosaic 密码 AES-GCM 测试';
  // 期望值来自 Node（OpenSSL）的 aes-256-gcm：密文 + 16 字节标签，和浏览器 WebCrypto 一样
  const expected =
      '0a6da57aac86e2fe22c7702b30c93928d0fbc077bd5bb9c9b38f4a1053b34022'
      'a7b55fdbbe648d64445ec599';

  test('加密结果和 OpenSSL 一样（密文 + 标签）', () {
    final sealed = aesGcmSeal(key: key, iv: iv, plaintext: utf8.encode(text));
    expect(_hex(sealed), expected);
  });

  test('空内容也有 16 字节标签', () {
    final sealed = aesGcmSeal(key: key, iv: iv, plaintext: const []);
    expect(_hex(sealed), 'f4c2db1dc38805a37b92171c5d0a81cc');
    expect(aesGcmOpen(key: key, iv: iv, sealed: sealed), isEmpty);
  });

  test('能解开 OpenSSL 加密的', () {
    final clear = aesGcmOpen(key: key, iv: iv, sealed: _unhex(expected));
    expect(utf8.decode(clear), text);
  });

  test('钥匙不对、IV 不对、改了一个字节、太短：都是 DecryptFailure', () {
    final sealed = _unhex(expected);
    final wrongKey = [...key]..[0] ^= 1;
    final wrongIv = [...iv]..[11] ^= 1;
    expect(
      () => aesGcmOpen(key: wrongKey, iv: iv, sealed: sealed),
      throwsA(isA<DecryptFailure>()),
    );
    expect(
      () => aesGcmOpen(key: key, iv: wrongIv, sealed: sealed),
      throwsA(isA<DecryptFailure>()),
    );
    for (final index in [0, 10, sealed.length - 1]) {
      final tampered = [...sealed]..[index] ^= 0x80;
      expect(
        () => aesGcmOpen(key: key, iv: iv, sealed: tampered),
        throwsA(isA<DecryptFailure>()),
        reason: '改了第 $index 个字节',
      );
    }
    expect(
      () => aesGcmOpen(key: key, iv: iv, sealed: sealed.sublist(0, 15)),
      throwsA(isA<DecryptFailure>()),
    );
  });

  test('钥匙、IV 长度不对是用错了，直接报错', () {
    expect(
      () => aesGcmSeal(key: key.sublist(0, 16), iv: iv, plaintext: [1]),
      throwsArgumentError,
    );
    expect(
      () => aesGcmSeal(key: key, iv: iv.sublist(0, 8), plaintext: [1]),
      throwsArgumentError,
    );
  });
}
