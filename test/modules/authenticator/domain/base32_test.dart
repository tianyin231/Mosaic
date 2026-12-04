import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mosaic/modules/authenticator/domain/base32.dart';
import 'package:mosaic/modules/authenticator/domain/otp_problem.dart';

Matcher _problem(OtpProblem p) =>
    throwsA(isA<OtpFormatException>().having((e) => e.problem, 'problem', p));

void main() {
  test('网站常见的写法都认：小写、空格分组、横线、末尾的 =', () {
    const expected = 'JBSWY3DPEHPK3PXP';
    for (final input in [
      'JBSWY3DPEHPK3PXP',
      'jbswy3dpehpk3pxp',
      'jbsw y3dp ehpk 3pxp',
      'JBSW-Y3DP-EHPK-3PXP',
      ' JBSWY3DPEHPK3PXP\n',
    ]) {
      expect(normalizeBase32(input), expected, reason: input);
      expect(encodeBase32(decodeBase32Secret(input)), expected, reason: input);
    }
    // 带补位的：RFC 6238 SHA256 测试密钥（32 字节）
    expect(
      utf8.decode(
        decodeBase32Secret(
          'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQGEZA====',
        ),
      ),
      '12345678901234567890123456789012',
    );
  });

  test('编码再解码能还原（各种长度）', () {
    for (var length = 10; length <= 70; length++) {
      final bytes = List<int>.generate(length, (i) => (i * 37 + length) & 0xFF);
      expect(decodeBase32Secret(encodeBase32(bytes)), bytes, reason: '$length');
    }
  });

  test('写错的密钥：说得出哪里不对（和栖钥的规则一样）', () {
    expect(() => decodeBase32Secret(''), _problem(OtpProblem.secretEmpty));
    expect(() => decodeBase32Secret(' - '), _problem(OtpProblem.secretEmpty));
    // 0、1、8 不是 Base32 字符（常见的抄错：把 O 抄成 0）
    expect(
      () => decodeBase32Secret('JBSWY3DPEHPK3PX0'),
      _problem(OtpProblem.secretInvalidChars),
    );
    expect(
      () => decodeBase32Secret('JBSWY3DPEHPK3PXP中'),
      _problem(OtpProblem.secretInvalidChars),
    );
    // 17 个字符：17 % 8 = 1，不可能
    expect(
      () => decodeBase32Secret('JBSWY3DPEHPK3PXPA'),
      _problem(OtpProblem.secretBadLength),
    );
    // 18 个字符 = 90 位，凑成 11 字节后多出 2 位，必须是 0：「Q」= 10000 可以，「R」= 10001 不行
    expect(
      () => decodeBase32Secret('JBSWY3DPEHPK3PXPAR'),
      _problem(OtpProblem.secretBadEnding),
    );
    expect(decodeBase32Secret('JBSWY3DPEHPK3PXPAQ'), hasLength(11));
    // 8 个字符 = 5 字节，太短
    expect(
      () => decodeBase32Secret('JBSWY3DP'),
      _problem(OtpProblem.secretTooShort),
    );
  });

  test('异常的文字里不带密钥（可能进日志）', () {
    try {
      decodeBase32Secret('JBSWY3DPEHPK3PX0');
      fail('应该报错');
    } on OtpFormatException catch (e) {
      expect(e.toString(), isNot(contains('JBSW')));
    }
  });
}
