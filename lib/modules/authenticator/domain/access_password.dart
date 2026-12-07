import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:mosaic/core/services/secure/password_seal.dart';
import 'package:mosaic/core/services/secure/pbkdf2.dart';
import 'package:mosaic/core/services/secure/secure_random.dart';

/// 访问密码（P6-9，模块说明第 2、10 节）：进「密码」前要输的、用户自己设的密码，数字、字母都行，不限规则。
///
/// **只挡界面**，不参与保险库的加密（钥匙照旧在系统安全存储里）。存的不是密码本身，是 PBKDF2 算出来的
/// 校验值，也放在系统安全存储里（`VaultStore.accessPasswordKeyName`）。
///
/// 校验值的字节：版本（1 字节，现在是 1）、PBKDF2 次数（4 字节大端）、盐（16 字节）、
/// PBKDF2-HMAC-SHA256 的结果（32 字节）。
class AccessPasswordHash {
  const AccessPasswordHash._(this.iterations, this.salt, this.hash);

  /// 给 [password] 新算一个（新的随机盐）
  static Future<AccessPasswordHash> create(
    String password, {
    required int iterations,
    required AccessPasswordHasher hasher,
  }) async {
    final salt = secureRandomBytes(_saltLength);
    return AccessPasswordHash._(
      iterations,
      salt,
      await hasher(password, salt, iterations),
    );
  }

  /// 读存着的字节。版本、长度、次数不对时抛 [FormatException]
  factory AccessPasswordHash.fromBytes(Uint8List bytes) {
    if (bytes.length != _length) {
      throw const FormatException('访问密码的校验值长度不对');
    }
    if (bytes[0] != _version) {
      throw FormatException('不认识的访问密码版本：${bytes[0]}');
    }
    final iterations = ByteData.sublistView(bytes, 1, 5).getUint32(0);
    if (iterations < 1 || iterations > maxPbkdf2Iterations) {
      throw FormatException('访问密码的 PBKDF2 次数不对：$iterations');
    }
    return AccessPasswordHash._(
      iterations,
      Uint8List.fromList(bytes.sublist(5, 5 + _saltLength)),
      Uint8List.fromList(bytes.sublist(5 + _saltLength)),
    );
  }

  final int iterations;
  final Uint8List salt;
  final Uint8List hash;

  Uint8List toBytes() {
    final out = Uint8List(_length)..[0] = _version;
    ByteData.sublistView(out, 1, 5).setUint32(0, iterations);
    out
      ..setAll(5, salt)
      ..setAll(5 + _saltLength, hash);
    return out;
  }

  /// [password] 对不对（比较时间和哪一位不同无关）
  Future<bool> verify(String password, AccessPasswordHasher hasher) async {
    final got = await hasher(password, salt, iterations);
    if (got.length != hash.length) return false;
    var diff = 0;
    for (var i = 0; i < hash.length; i++) {
      diff |= got[i] ^ hash[i];
    }
    return diff == 0;
  }

  static const int _version = 1;
  static const int _saltLength = 16;
  static const int _hashLength = 32;
  static const int _length = 1 + 4 + _saltLength + _hashLength;
}

/// 访问密码的 PBKDF2 次数。比备份密码（60 万次）少：校验值和保险库的钥匙放在一起，
/// 能拿到它的人也能直接拿到钥匙，次数只是让人难从校验值反推出密码（用户可能在别处也用它）；
/// 每次解锁都要算，手机上零点几秒
const int defaultAccessPasswordIterations = 100000;

/// 算校验值：（密码，盐，次数）→ 32 字节。平时是 [isolateAccessPasswordHasher]，测试里换成直接算的
typedef AccessPasswordHasher = Future<Uint8List> Function(
  String password,
  Uint8List salt,
  int iterations,
);

/// 放进后台 isolate 算（不卡界面）
Future<Uint8List> isolateAccessPasswordHasher(
  String password,
  Uint8List salt,
  int iterations,
) => Isolate.run(() => deriveAccessPasswordHash(password, salt, iterations));

/// PBKDF2-HMAC-SHA256（密码按 UTF-8，原样，不去空格）
Uint8List deriveAccessPasswordHash(
  String password,
  List<int> salt,
  int iterations,
) => pbkdf2HmacSha256(
  password: utf8.encode(password),
  salt: salt,
  iterations: iterations,
);
