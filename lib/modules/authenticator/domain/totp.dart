import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:mosaic/modules/authenticator/domain/base32.dart';
import 'package:mosaic/modules/authenticator/domain/otp_problem.dart';

/// TOTP 用的哈希算法。[label] 是 `otpauth://` 链接和栖钥文件里的写法。
enum OtpAlgorithm {
  sha1('SHA1'),
  sha256('SHA256'),
  sha512('SHA512');

  const OtpAlgorithm(this.label);

  final String label;

  /// 认 `SHA1`、`sha256`、`SHA-512` 这些写法；不认识的返回 null。
  static OtpAlgorithm? parse(String text) {
    final s = text.toUpperCase().replaceAll('-', '');
    for (final a in values) {
      if (a.label == s) return a;
    }
    return null;
  }

  Hash get _hash => switch (this) {
    sha1 => _sha1,
    sha256 => _sha256,
    sha512 => _sha512,
  };
}

// crypto 包的 sha1 / sha256 / sha512 和枚举值重名，换个名字拿出来
const Hash _sha1 = sha1;
const Hash _sha256 = sha256;
const Hash _sha512 = sha512;

/// 支持的位数（和栖钥一样）。
const List<int> supportedOtpDigits = [6, 8];

/// 支持的周期范围（秒，整数，和栖钥一样）。
const int minOtpPeriod = 15;
const int maxOtpPeriod = 120;

/// 一个条目的验证码设置（数据格式里的 `otp`，`docs/modules/authenticator.md` 5.1 节）。
///
/// 创建时就检查（不对的抛 [OtpFormatException]），所以拿到的一定能算出验证码。
/// 默认 SHA1、6 位、30 秒（几乎所有网站都是这样）。
class OtpParams {
  OtpParams({
    required String secret,
    this.algorithm = OtpAlgorithm.sha1,
    this.digits = 6,
    this.period = 30,
  }) : secret = normalizeBase32(secret),
       key = decodeBase32Secret(secret) {
    if (!supportedOtpDigits.contains(digits)) {
      throw const OtpFormatException(OtpProblem.unsupportedDigits);
    }
    if (period < minOtpPeriod || period > maxOtpPeriod) {
      throw const OtpFormatException(OtpProblem.unsupportedPeriod);
    }
  }

  /// 规范的 Base32（大写、没有空格横线和 `=`）。
  final String secret;
  final OtpAlgorithm algorithm;
  final int digits;
  final int period;

  /// 解好的密钥字节。
  final Uint8List key;

  @override
  bool operator ==(Object other) =>
      other is OtpParams &&
      other.secret == secret &&
      other.algorithm == algorithm &&
      other.digits == digits &&
      other.period == period;

  @override
  int get hashCode => Object.hash(secret, algorithm, digits, period);

  // 不带密钥：可能进日志
  @override
  String toString() => 'OtpParams(${algorithm.label}, $digits 位, $period 秒)';
}

/// [at] 这一刻的验证码（RFC 6238）。
String totpCode(OtpParams otp, DateTime at) => hotpCode(
  key: otp.key,
  counter: _seconds(at) ~/ otp.period,
  algorithm: otp.algorithm,
  digits: otp.digits,
);

/// [at] 这一刻的验证码还能用几秒（1 到 period）。
int totpSecondsLeft(OtpParams otp, DateTime at) =>
    otp.period - _seconds(at) % otp.period;

/// 按计数算验证码（RFC 4226 的 HOTP，TOTP 的计数 = 时间 ÷ 周期）。
String hotpCode({
  required List<int> key,
  required int counter,
  required OtpAlgorithm algorithm,
  required int digits,
}) {
  final message = Uint8List(8)..buffer.asByteData().setUint64(0, counter);
  final hash = Hmac(algorithm._hash, key).convert(message).bytes;
  // 动态截取：最后一个字节的低 4 位是起点，取 4 个字节，去掉最高位
  final offset = hash.last & 0x0F;
  final binary =
      ((hash[offset] & 0x7F) << 24) |
      (hash[offset + 1] << 16) |
      (hash[offset + 2] << 8) |
      hash[offset + 3];
  var modulus = 1;
  for (var i = 0; i < digits; i++) {
    modulus *= 10;
  }
  return (binary % modulus).toString().padLeft(digits, '0');
}

int _seconds(DateTime at) => at.millisecondsSinceEpoch ~/ 1000;
