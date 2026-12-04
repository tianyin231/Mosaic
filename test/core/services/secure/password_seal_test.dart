import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mosaic/core/services/secure/aes_gcm.dart';
import 'package:mosaic/core/services/secure/password_seal.dart';

void main() {
  // 少算几次，测试快一点；真正的 60 万次由下面栖钥的文件覆盖
  const fast = 1000;

  Future<PasswordSealed> seal(String password, String text) => sealWithPassword(
    format: 'test',
    version: 1,
    password: password,
    plaintext: utf8.encode(text),
    iterations: fast,
  );

  test('加密再解开；变成 JSON 再读回来也一样', () async {
    final sealed = await seal('口令 123', '{"hello":"世界"}');
    final json = jsonDecode(jsonEncode(sealed.toJson()));
    expect(json, containsPair('kdf', 'PBKDF2-SHA256'));
    expect(json, containsPair('iterations', fast));
    final back = PasswordSealed.fromJson(json);
    expect(
      utf8.decode(await openWithPassword(back, '口令 123')),
      '{"hello":"世界"}',
    );
  });

  test('每次加密的盐和 IV 都不一样', () async {
    final a = await seal('p', 'same');
    final b = await seal('p', 'same');
    expect(a.salt, isNot(b.salt));
    expect(a.iv, isNot(b.iv));
    expect(a.data, isNot(b.data));
  });

  test('口令不对、内容被改过：DecryptFailure', () async {
    final sealed = await seal('right', 'secret text');
    await expectLater(
      openWithPassword(sealed, 'wrong'),
      throwsA(isA<DecryptFailure>()),
    );
    final json = sealed.toJson();
    final data = base64.decode(json['data']! as String)..[0] ^= 1;
    json['data'] = base64.encode(data);
    await expectLater(
      openWithPassword(PasswordSealed.fromJson(json), 'right'),
      throwsA(isA<DecryptFailure>()),
    );
  });

  test('读到不像加密备份的东西：FormatException', () async {
    final good = (await seal('p', 'x')).toJson();
    Map<String, Object?> without(String key) => {...good}..remove(key);
    final bad = <Object?>[
      null,
      'text',
      [1, 2],
      without('format'),
      without('salt'),
      {...good, 'format': ''},
      {...good, 'version': '1'},
      {...good, 'kdf': 'scrypt'},
      {...good, 'iterations': 0},
      {...good, 'iterations': maxPbkdf2Iterations + 1},
      {...good, 'iterations': 600000.5},
      {...good, 'salt': '不是 base64'},
      {...good, 'salt': base64.encode(List.filled(8, 0))},
      {...good, 'iv': base64.encode(List.filled(16, 0))},
      {...good, 'data': base64.encode(List.filled(4, 0))},
    ];
    for (final json in bad) {
      expect(
        () => PasswordSealed.fromJson(json),
        throwsFormatException,
        reason: '$json',
      );
    }
  });

  test('能解开栖钥自己生成的加密备份（60 万次，浏览器 WebCrypto 的格式）', () async {
    // test/fixtures/authenticator/quietkey_backup.json：用栖钥的 core.mjs（提交 2fbd2bc）在 Node 里生成，
    // 只有公开的测试密钥，口令「栖钥 test 密码」
    final file = File('test/fixtures/authenticator/quietkey_backup.json');
    final sealed = PasswordSealed.fromJson(jsonDecode(file.readAsStringSync()));
    expect(sealed.format, 'quietkey');
    expect(sealed.version, 1);
    expect(sealed.iterations, defaultPbkdf2Iterations);

    final clear = await openWithPassword(sealed, '栖钥 test 密码');
    final accounts = jsonDecode(utf8.decode(clear)) as List<Object?>;
    expect(accounts, hasLength(2));
    expect(accounts.first, containsPair('secret', 'JBSWY3DPEHPK3PXP'));
    expect(accounts.last, containsPair('issuer', '测试服务'));
    expect(accounts.last, containsPair('account', '中文账号'));
    expect(accounts.last, containsPair('algorithm', 'SHA256'));
    expect(accounts.last, containsPair('digits', 8));
  });
}
