import 'dart:math';
import 'dart:typed_data';

/// 系统的安全随机数（加密用的钥匙、盐、IV，密码生成器）。
///
/// `Random.secure()` 用的是操作系统的随机源（Windows 的 BCryptGenRandom、安卓的 /dev/urandom），
/// 不是普通的伪随机数，猜不出来。
final Random secureRandom = Random.secure();

/// [length] 个安全随机字节。
Uint8List secureRandomBytes(int length) {
  final bytes = Uint8List(length);
  for (var i = 0; i < length; i++) {
    bytes[i] = secureRandom.nextInt(256);
  }
  return bytes;
}
