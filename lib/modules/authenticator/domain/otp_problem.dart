/// 验证码的设置哪里不对。界面按它显示对应的文案（`domain/` 里不放界面文字）。
enum OtpProblem {
  /// 密钥是空的
  secretEmpty,

  /// 密钥里有 Base32 以外的字符（只能是 A–Z、2–7，空格、横线、末尾的 `=` 会自动去掉）
  secretInvalidChars,

  /// 长度不对（Base32 去掉补位后不可能是这个长度），多半是少抄了几位
  secretBadLength,

  /// 最后一个字符多出来的几位不是 0，多半是最后一位抄错了
  secretBadEnding,

  /// 太短：至少 16 个字符（10 字节）。和栖钥的规则一样
  secretTooShort,

  /// 算法只支持 SHA1、SHA256、SHA512
  unsupportedAlgorithm,

  /// 位数只支持 6、8
  unsupportedDigits,

  /// 周期只支持 15–120 秒的整数
  unsupportedPeriod,

  /// 不是 `otpauth://totp/` 链接（HOTP、Google 身份验证器的迁移二维码都不支持，和栖钥一样）
  notTotpLink,
}

/// 验证码的设置不对（密钥抄错了、参数不支持）。
class OtpFormatException implements Exception {
  const OtpFormatException(this.problem);

  final OtpProblem problem;

  // 不带密钥本身：异常可能进日志
  @override
  String toString() => 'OtpFormatException(${problem.name})';
}
