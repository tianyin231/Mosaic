import 'package:mosaic/modules/authenticator/domain/otp_problem.dart';
import 'package:mosaic/modules/authenticator/domain/totp.dart';

/// 从验证链接里读出来的东西：验证码设置 + 服务名、账号（可能是空的）。
class OtpUri {
  const OtpUri({required this.otp, this.issuer = '', this.account = ''});

  final OtpParams otp;

  /// 服务名（`issuer`，比如「GitHub」）
  final String issuer;

  /// 账号（比如邮箱）
  final String account;
}

/// 这段文字看起来是不是验证链接（输入框里粘贴的是密钥还是链接）。
bool looksLikeOtpUri(String text) =>
    text.trimLeft().toLowerCase().startsWith('otpauth');

/// 二维码里的文字是什么（P6-7，ADR-0024）
enum OtpQrKind {
  /// 验证链接（`otpauth://`）
  link,

  /// 只有密钥（少见）
  secret,

  /// 谷歌身份验证器「转移账号」的（`otpauth-migration://`），不支持
  migration,

  /// 别的（网址之类）
  other,
}

/// 认出来的二维码文字是哪一种：验证链接、密钥能填进密钥框，别的不填
OtpQrKind otpQrKindOf(String text) {
  final t = text.trim();
  if (t.toLowerCase().startsWith('otpauth-migration:')) {
    return OtpQrKind.migration;
  }
  if (looksLikeOtpUri(t)) return OtpQrKind.link;
  try {
    OtpParams(secret: t);
    return OtpQrKind.secret;
  } on OtpFormatException {
    return OtpQrKind.other;
  }
}

/// 读 `otpauth://totp/<服务>:<账号>?secret=…&issuer=…&algorithm=…&digits=…&period=…`。
///
/// 规则和栖钥的 `parseUri` 一样：
/// - 只认 `totp`（HOTP、`otpauth-migration://` 都不支持）
/// - 服务名优先用 `issuer` 参数；没有时用标签里冒号前面的部分
/// - 算法、位数、周期没写（或写的是空的）时用默认的 SHA1、6 位、30 秒
///
/// 不对的抛 [OtpFormatException]（不带链接内容：可能进日志）。
OtpUri parseOtpUri(String text) {
  final Uri uri;
  try {
    uri = Uri.parse(text.trim());
  } on FormatException {
    throw const OtpFormatException(OtpProblem.notTotpLink);
  }
  if (uri.scheme.toLowerCase() != 'otpauth' ||
      uri.host.toLowerCase() != 'totp') {
    throw const OtpFormatException(OtpProblem.notTotpLink);
  }
  final Map<String, String> query;
  final String label;
  try {
    query = uri.queryParameters;
    label = Uri.decodeComponent(
      uri.path.startsWith('/') ? uri.path.substring(1) : uri.path,
    );
  } on FormatException {
    // 百分号编码写坏了
    throw const OtpFormatException(OtpProblem.notTotpLink);
  } on ArgumentError {
    throw const OtpFormatException(OtpProblem.notTotpLink);
  }

  final issuerParam = (query['issuer'] ?? '').trim();
  final colon = issuerParam.isNotEmpty && label.startsWith('$issuerParam:')
      ? issuerParam.length
      : label.indexOf(':');
  final issuer = issuerParam.isNotEmpty
      ? issuerParam
      : (colon >= 0 ? label.substring(0, colon) : label).trim();
  final account = (colon >= 0 ? label.substring(colon + 1) : label).trim();

  String? param(String name) {
    final v = query[name]?.trim();
    return v == null || v.isEmpty ? null : v;
  }

  final algorithmText = param('algorithm');
  final algorithm = algorithmText == null
      ? OtpAlgorithm.sha1
      : OtpAlgorithm.parse(algorithmText);
  if (algorithm == null) {
    throw const OtpFormatException(OtpProblem.unsupportedAlgorithm);
  }
  final digits = _intParam(param('digits'), 6, OtpProblem.unsupportedDigits);
  final period = _intParam(param('period'), 30, OtpProblem.unsupportedPeriod);

  return OtpUri(
    otp: OtpParams(
      secret: query['secret'] ?? '',
      algorithm: algorithm,
      digits: digits,
      period: period,
    ),
    issuer: issuer,
    account: account,
  );
}

int _intParam(String? text, int fallback, OtpProblem problem) {
  if (text == null) return fallback;
  final value = int.tryParse(text);
  if (value == null) throw OtpFormatException(problem);
  return value;
}
