import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:mosaic/core/services/secure/aes_gcm.dart';
import 'package:mosaic/core/services/secure/pbkdf2.dart';
import 'package:mosaic/core/services/secure/secure_random.dart';

/// 默认的 PBKDF2 次数：OWASP 现在给 PBKDF2-HMAC-SHA256 推荐的数字，栖钥也用它。
const int defaultPbkdf2Iterations = 600000;

/// 读文件时允许的最多次数：别人做的文件写一个天文数字，App 就会一直算下去。
const int maxPbkdf2Iterations = 10000000;

/// 盐的长度（字节）。
const int passwordSaltLength = 16;

/// 用口令加密的一份数据（加密备份文件）。
///
/// JSON 的样子和栖钥的加密备份一样（`docs/modules/authenticator.md` 5.3、5.4 节）：
/// `{"format":…,"version":…,"kdf":"PBKDF2-SHA256","iterations":…,"salt":…,"iv":…,"data":…}`，
/// 口令 → PBKDF2-HMAC-SHA256（16 字节随机盐）→ AES-256-GCM（12 字节随机 IV），三段字节都是标准 base64。
/// [format]、[version] 由用的地方自己定、自己检查（栖钥是 `quietkey` / 1）。
class PasswordSealed {
  const PasswordSealed({
    required this.format,
    required this.version,
    required this.iterations,
    required this.salt,
    required this.iv,
    required this.data,
  });

  /// 读 [json]（`jsonDecode` 的结果）。缺字段、类型不对、base64 坏了、长度不对、
  /// 不认识的 kdf、次数超出范围，都抛 [FormatException]。
  factory PasswordSealed.fromJson(Object? json) {
    if (json is! Map) throw const FormatException('不是加密备份（不是 JSON 对象）');
    final format = json['format'];
    final version = json['version'];
    final kdfName = json['kdf'];
    final iterations = json['iterations'];
    if (format is! String || format.isEmpty) {
      throw const FormatException('加密备份缺少 format');
    }
    if (version is! int) throw const FormatException('加密备份缺少 version');
    if (kdfName != kdf) throw FormatException('不认识的 kdf：$kdfName');
    if (iterations is! int ||
        iterations < 1 ||
        iterations > maxPbkdf2Iterations) {
      throw FormatException('PBKDF2 次数不对：$iterations');
    }
    final salt = _bytes(json, 'salt');
    final iv = _bytes(json, 'iv');
    final data = _bytes(json, 'data');
    if (salt.length != passwordSaltLength) {
      throw const FormatException('盐的长度不对');
    }
    if (iv.length != aesGcmIvLength) {
      throw const FormatException('IV 的长度不对');
    }
    if (data.length < aesGcmTagLength) {
      throw const FormatException('密文太短');
    }
    return PasswordSealed(
      format: format,
      version: version,
      iterations: iterations,
      salt: salt,
      iv: iv,
      data: data,
    );
  }

  /// 只认这一种（栖钥也只有这一种）。
  static const String kdf = 'PBKDF2-SHA256';

  final String format;
  final int version;
  final int iterations;
  final Uint8List salt;
  final Uint8List iv;

  /// AES-GCM 的「密文 + 16 字节标签」。
  final Uint8List data;

  Map<String, Object> toJson() => {
    'format': format,
    'version': version,
    'kdf': kdf,
    'iterations': iterations,
    'salt': base64.encode(salt),
    'iv': base64.encode(iv),
    'data': base64.encode(data),
  };

  static Uint8List _bytes(Map<dynamic, dynamic> json, String key) {
    final value = json[key];
    if (value is! String) throw FormatException('加密备份缺少 $key');
    try {
      return base64.decode(value);
    } on FormatException {
      throw FormatException('加密备份的 $key 不是 base64');
    }
  }
}

/// 用 [password] 加密 [plaintext]：每次都是新的随机盐和 IV。
///
/// PBKDF2 要算一两秒，放在后台 isolate 里，界面不卡。
Future<PasswordSealed> sealWithPassword({
  required String format,
  required int version,
  required String password,
  required List<int> plaintext,
  int iterations = defaultPbkdf2Iterations,
}) {
  final passwordBytes = utf8.encode(password);
  final clear = Uint8List.fromList(plaintext);
  return Isolate.run(
    () => _seal(format, version, passwordBytes, clear, iterations),
  );
}

/// 用 [password] 解开 [sealed]。口令不对、文件被改过都抛 `DecryptFailure`（`aes_gcm.dart`）。
///
/// 口令按 UTF-8 编码，不做别的处理（和浏览器的 `TextEncoder` 一样，栖钥的备份才对得上）。
Future<Uint8List> openWithPassword(PasswordSealed sealed, String password) {
  final passwordBytes = utf8.encode(password);
  return Isolate.run(() => _open(sealed, passwordBytes));
}

PasswordSealed _seal(
  String format,
  int version,
  Uint8List password,
  Uint8List plaintext,
  int iterations,
) {
  final salt = secureRandomBytes(passwordSaltLength);
  final iv = secureRandomBytes(aesGcmIvLength);
  final key = pbkdf2HmacSha256(
    password: password,
    salt: salt,
    iterations: iterations,
  );
  return PasswordSealed(
    format: format,
    version: version,
    iterations: iterations,
    salt: salt,
    iv: iv,
    data: aesGcmSeal(key: key, iv: iv, plaintext: plaintext),
  );
}

Uint8List _open(PasswordSealed sealed, Uint8List password) {
  final key = pbkdf2HmacSha256(
    password: password,
    salt: sealed.salt,
    iterations: sealed.iterations,
  );
  return aesGcmOpen(key: key, iv: sealed.iv, sealed: sealed.data);
}
