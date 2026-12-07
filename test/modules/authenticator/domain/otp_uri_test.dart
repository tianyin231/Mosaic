import 'package:flutter_test/flutter_test.dart';
import 'package:mosaic/modules/authenticator/domain/otp_problem.dart';
import 'package:mosaic/modules/authenticator/domain/otp_uri.dart';
import 'package:mosaic/modules/authenticator/domain/totp.dart';

Matcher _problem(OtpProblem p) =>
    throwsA(isA<OtpFormatException>().having((e) => e.problem, 'problem', p));

void main() {
  const secret = 'JBSWY3DPEHPK3PXP';

  test('栖钥测试里的那条链接：服务、账号、参数都读对', () {
    final r = parseOtpUri(
      'otpauth://totp/GitHub:alex%40example.com?secret=$secret'
      '&issuer=GitHub&algorithm=SHA256&digits=8&period=60',
    );
    expect(r.issuer, 'GitHub');
    expect(r.account, 'alex@example.com');
    expect(
      r.otp,
      OtpParams(
        secret: secret,
        algorithm: OtpAlgorithm.sha256,
        digits: 8,
        period: 60,
      ),
    );
  });

  test('没写参数用默认的；没有 issuer 时用标签冒号前面的；中文、空格', () {
    final r = parseOtpUri(
      '  otpauth://totp/%E6%B5%8B%E8%AF%95%E6%9C%8D%E5%8A%A1:%20%E4%B8%AD%E6%96%87?secret=jbsw%20y3dp%20ehpk%203pxp  ',
    );
    expect(r.issuer, '测试服务');
    expect(r.account, '中文');
    expect(r.otp.secret, secret);
    expect(r.otp.algorithm, OtpAlgorithm.sha1);
    expect(r.otp.digits, 6);
    expect(r.otp.period, 30);
  });

  test('issuer 里有冒号也能分开；标签没有冒号时整个当账号', () {
    final a = parseOtpUri('otpauth://totp/A:B:me?secret=$secret&issuer=A:B');
    expect((a.issuer, a.account), ('A:B', 'me'));
    final b = parseOtpUri('otpauth://totp/me?secret=$secret');
    expect((b.issuer, b.account), ('me', 'me'));
    final c = parseOtpUri('otpauth://totp/me?secret=$secret&issuer=Site');
    expect((c.issuer, c.account), ('Site', 'me'));
    // 参数写成空的：用默认值（和栖钥一样）
    final d = parseOtpUri(
      'otpauth://totp/x?secret=$secret&digits=&period=&algorithm=',
    );
    expect((d.otp.digits, d.otp.period), (6, 30));
  });

  test('不支持的：HOTP、迁移二维码、别的链接、参数不对', () {
    expect(
      () => parseOtpUri('otpauth://hotp/A?secret=$secret'),
      _problem(OtpProblem.notTotpLink),
    );
    expect(
      () => parseOtpUri('otpauth-migration://offline?data=test'),
      _problem(OtpProblem.notTotpLink),
    );
    expect(
      () => parseOtpUri('https://example.com/?secret=$secret'),
      _problem(OtpProblem.notTotpLink),
    );
    expect(
      () => parseOtpUri('otpauth://totp/%E0%A4%A?secret=$secret'),
      _problem(OtpProblem.notTotpLink),
    );
    expect(
      () => parseOtpUri('otpauth://totp/A?secret=$secret&algorithm=MD5'),
      _problem(OtpProblem.unsupportedAlgorithm),
    );
    expect(
      () => parseOtpUri('otpauth://totp/A?secret=$secret&digits=7'),
      _problem(OtpProblem.unsupportedDigits),
    );
    expect(
      () => parseOtpUri('otpauth://totp/A?secret=$secret&period=abc'),
      _problem(OtpProblem.unsupportedPeriod),
    );
    expect(
      () => parseOtpUri('otpauth://totp/A?issuer=A'),
      _problem(OtpProblem.secretEmpty),
    );
  });

  test('错误里不带链接内容（可能进日志）', () {
    try {
      parseOtpUri('otpauth://totp/A?secret=NOTVALID1&issuer=A');
      fail('应该报错');
    } on OtpFormatException catch (e) {
      expect(e.toString(), isNot(contains('NOTVALID1')));
    }
  });

  test('looksLikeOtpUri', () {
    expect(looksLikeOtpUri(' OTPAUTH://totp/x'), isTrue);
    expect(looksLikeOtpUri(secret), isFalse);
  });

  test('otpQrKindOf：二维码里的文字是哪一种', () {
    expect(otpQrKindOf(' otpauth://totp/x?secret=$secret\n'), OtpQrKind.link);
    expect(otpQrKindOf('GEZD GNBV GY3T QOJQ'), OtpQrKind.secret);
    // 也以 otpauth 开头，但不是验证链接
    expect(
      otpQrKindOf('OTPAUTH-MIGRATION://offline?data=abc'),
      OtpQrKind.migration,
    );
    expect(otpQrKindOf('https://example.com/login'), OtpQrKind.other);
    expect(otpQrKindOf('x'), OtpQrKind.other);
  });
}
