import 'package:flutter_test/flutter_test.dart';
import 'package:mosaic/modules/authenticator/domain/otp_problem.dart';
import 'package:mosaic/modules/authenticator/domain/totp.dart';

DateTime _at(int seconds) =>
    DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true);

Matcher _problem(OtpProblem p) =>
    throwsA(isA<OtpFormatException>().having((e) => e.problem, 'problem', p));

void main() {
  // RFC 6238 附录 B 的测试密钥（ASCII 的 1234567890… 编成 Base32）
  final rfc = {
    OtpAlgorithm.sha1: OtpParams(
      secret: 'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ',
      algorithm: OtpAlgorithm.sha1,
      digits: 8,
    ),
    OtpAlgorithm.sha256: OtpParams(
      secret: 'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQGEZA====',
      algorithm: OtpAlgorithm.sha256,
      digits: 8,
    ),
    OtpAlgorithm.sha512: OtpParams(
      secret:
          'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ'
          'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQGEZDGNA=',
      algorithm: OtpAlgorithm.sha512,
      digits: 8,
    ),
  };

  // RFC 6238 附录 B 的表：时间（秒） → SHA1、SHA256、SHA512 的 8 位验证码
  const table = {
    59: ['94287082', '46119246', '90693936'],
    1111111109: ['07081804', '68084774', '25091201'],
    1111111111: ['14050471', '67062674', '99943326'],
    1234567890: ['89005924', '91819424', '93441116'],
    2000000000: ['69279037', '90698825', '38618901'],
    20000000000: ['65353130', '77737706', '47863826'],
  };

  for (final MapEntry(key: seconds, value: codes) in table.entries) {
    test('RFC 6238 测试向量：T = $seconds', () {
      expect(totpCode(rfc[OtpAlgorithm.sha1]!, _at(seconds)), codes[0]);
      expect(totpCode(rfc[OtpAlgorithm.sha256]!, _at(seconds)), codes[1]);
      expect(totpCode(rfc[OtpAlgorithm.sha512]!, _at(seconds)), codes[2]);
    });
  }

  test('常见的 6 位：开头的 0 不丢', () {
    // 期望值来自 Python 的 hmac：栖钥 README 里的公开测试密钥
    final otp = OtpParams(secret: 'JBSWY3DPEHPK3PXP');
    expect(totpCode(otp, _at(0)), '282760');
    expect(totpCode(otp, _at(1700000000)), '324550');
    expect(totpCode(otp, _at(1700000000)), hasLength(6));
  });

  test('还剩几秒：周期开头是满的，最后一秒是 1', () {
    final otp = OtpParams(secret: 'JBSWY3DPEHPK3PXP');
    expect(totpSecondsLeft(otp, _at(60)), 30);
    expect(totpSecondsLeft(otp, _at(61)), 29);
    expect(totpSecondsLeft(otp, _at(89)), 1);
    final slow = OtpParams(secret: 'JBSWY3DPEHPK3PXP', period: 60);
    expect(totpSecondsLeft(slow, _at(61)), 59);
    // 同一个周期里验证码不变，下一个周期变
    expect(totpCode(otp, _at(60)), totpCode(otp, _at(89)));
    expect(totpCode(otp, _at(89)), isNot(totpCode(otp, _at(90))));
  });

  test('算法的各种写法', () {
    expect(OtpAlgorithm.parse('SHA1'), OtpAlgorithm.sha1);
    expect(OtpAlgorithm.parse('sha256'), OtpAlgorithm.sha256);
    expect(OtpAlgorithm.parse('SHA-512'), OtpAlgorithm.sha512);
    expect(OtpAlgorithm.parse('MD5'), isNull);
  });

  test('只支持 6、8 位和 15–120 秒（和栖钥一样）', () {
    OtpParams make({int digits = 6, int period = 30}) =>
        OtpParams(secret: 'JBSWY3DPEHPK3PXP', digits: digits, period: period);
    expect(make(digits: 8).digits, 8);
    expect(make(period: 15).period, 15);
    expect(make(period: 120).period, 120);
    expect(() => make(digits: 7), _problem(OtpProblem.unsupportedDigits));
    expect(() => make(digits: 10), _problem(OtpProblem.unsupportedDigits));
    expect(() => make(period: 14), _problem(OtpProblem.unsupportedPeriod));
    expect(() => make(period: 121), _problem(OtpProblem.unsupportedPeriod));
    expect(
      () => OtpParams(secret: 'JBSWY3DP!HPK3PXP'),
      _problem(OtpProblem.secretInvalidChars),
    );
  });

  test('密钥存成规范的样子；写法不同的同一个密钥算相等', () {
    final a = OtpParams(secret: 'jbsw y3dp ehpk 3pxp');
    final b = OtpParams(secret: 'JBSWY3DPEHPK3PXP');
    expect(a.secret, 'JBSWY3DPEHPK3PXP');
    expect(a, b);
    expect(a.hashCode, b.hashCode);
    expect(a, isNot(OtpParams(secret: 'JBSWY3DPEHPK3PXP', digits: 8)));
  });

  test('toString 不带密钥（可能进日志）', () {
    final otp = OtpParams(secret: 'JBSWY3DPEHPK3PXP');
    expect(otp.toString(), isNot(contains('JBSW')));
    expect(otp.toString(), contains('SHA1'));
  });
}
