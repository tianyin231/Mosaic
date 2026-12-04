import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mosaic/core/services/secure/pbkdf2.dart';

String _hex(List<int> bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

void main() {
  // RFC 7914 第 11 节：PBKDF2-HMAC-SHA256 的官方测试向量（Python hashlib 也核对过）
  test('RFC 7914：passwd / salt / 1 次 / 64 字节（跨两块）', () {
    final out = pbkdf2HmacSha256(
      password: utf8.encode('passwd'),
      salt: utf8.encode('salt'),
      iterations: 1,
      length: 64,
    );
    expect(
      _hex(out),
      '55ac046e56e3089fec1691c22544b605f94185216dde0465e68b9d57c20dacbc'
      '49ca9cccf179b645991664b39d77ef317c71b845b1e30bd509112041d3a19783',
    );
  });

  test('RFC 7914：Password / NaCl / 80000 次 / 64 字节', () {
    final out = pbkdf2HmacSha256(
      password: utf8.encode('Password'),
      salt: utf8.encode('NaCl'),
      iterations: 80000,
      length: 64,
    );
    expect(
      _hex(out),
      '4ddcd8f60b98be21830cee5ef22701f9641a4418d04c0414aeff08876b34ab56'
      'a1d425a1225833549adb841b51c9b3176a272bdebba1d078478f62b397f33c8d',
    );
  });

  test('中文口令按 UTF-8；只要一部分长度时取前面的', () {
    // 期望值来自 Python：hashlib.pbkdf2_hmac('sha256', '栖钥 test 密码'.encode(), bytes(range(16)), 1000, 32)
    final salt = List<int>.generate(16, (i) => i);
    final full = pbkdf2HmacSha256(
      password: utf8.encode('栖钥 test 密码'),
      salt: salt,
      iterations: 1000,
    );
    expect(
      _hex(full),
      '0ebd9f98061e2024148d4c807af2e42375934c6a23240410475dea97de950e8e',
    );
    final short = pbkdf2HmacSha256(
      password: utf8.encode('栖钥 test 密码'),
      salt: salt,
      iterations: 1000,
      length: 20,
    );
    expect(_hex(short), _hex(full.sublist(0, 20)));
  });

  test('次数、长度不对直接报错', () {
    expect(
      () => pbkdf2HmacSha256(password: [1], salt: [2], iterations: 0),
      throwsArgumentError,
    );
    expect(
      () =>
          pbkdf2HmacSha256(password: [1], salt: [2], iterations: 1, length: 0),
      throwsArgumentError,
    );
  });
}
