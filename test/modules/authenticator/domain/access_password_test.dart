import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mosaic/core/services/secure/pbkdf2.dart';
import 'package:mosaic/modules/authenticator/domain/access_password.dart';

Future<Uint8List> _direct(String p, Uint8List salt, int i) async =>
    deriveAccessPasswordHash(p, salt, i);

/// 访问密码的校验值（P6-9）
void main() {
  Future<AccessPasswordHash> make(String p, {int iterations = 1000}) =>
      AccessPasswordHash.create(p, iterations: iterations, hasher: _direct);

  test('对的能过，错的不行；原样比（空格、大小写都算），中文、表情都行', () async {
    final h = await make('Open 芝麻 🔑');
    expect(await h.verify('Open 芝麻 🔑', _direct), isTrue);
    for (final wrong in ['open 芝麻 🔑', 'Open 芝麻 🔑 ', 'Open芝麻🔑', '', 'x']) {
      expect(await h.verify(wrong, _direct), isFalse, reason: wrong);
    }
    // 只有一个数字也行（不限规则）
    final short = await make('7');
    expect(await short.verify('7', _direct), isTrue);
  });

  test('存成字节再读回来还能用；每次的盐都不一样；不存密码本身', () async {
    final a = await make('1234', iterations: 2000);
    final b = await make('1234', iterations: 2000);
    final bytes = a.toBytes();
    expect(bytes.length, 53);
    expect(bytes[0], 1); // 版本
    expect(bytes.sublist(1, 5), [0, 0, 7, 208]); // 2000，大端
    expect(a.salt, isNot(b.salt));
    expect(a.hash, isNot(b.hash));
    final back = AccessPasswordHash.fromBytes(bytes);
    expect(back.iterations, 2000);
    expect(await back.verify('1234', _direct), isTrue);
    expect(await back.verify('1235', _direct), isFalse);
    // 就是 PBKDF2-HMAC-SHA256（UTF-8 的密码、存着的盐和次数）
    expect(
      back.hash,
      pbkdf2HmacSha256(
        password: '1234'.codeUnits,
        salt: a.salt,
        iterations: 2000,
      ),
    );
  });

  test('读到不对的字节：长度、版本、次数不对都报错', () {
    Uint8List good() => Uint8List(53)
      ..[0] = 1
      ..[4] = 10;
    expect(AccessPasswordHash.fromBytes(good()).iterations, 10);
    expect(
      () => AccessPasswordHash.fromBytes(Uint8List(52)),
      throwsFormatException,
    );
    expect(
      () => AccessPasswordHash.fromBytes(good()..[0] = 2),
      throwsFormatException,
    );
    expect(
      () => AccessPasswordHash.fromBytes(good()..[4] = 0),
      throwsFormatException,
    );
    expect(
      () => AccessPasswordHash.fromBytes(good()..[1] = 0xff),
      throwsFormatException,
    );
  });

  test('平时 10 万次，放进后台 isolate 算，结果和直接算的一样', () async {
    expect(defaultAccessPasswordIterations, 100000);
    final salt = Uint8List.fromList(List.generate(16, (i) => i));
    expect(
      await isolateAccessPasswordHasher('密码', salt, 500),
      deriveAccessPasswordHash('密码', salt, 500),
    );
  });
}
