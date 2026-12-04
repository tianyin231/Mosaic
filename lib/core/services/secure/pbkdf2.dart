import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// PBKDF2-HMAC-SHA256（RFC 8018 第 5.2 节）：把口令慢慢「搅」成钥匙，猜口令的人每猜一次都要算这么多遍。
///
/// 用 `crypto` 包的 HMAC 自己串起来，而不用 `cryptography` 包自带的：实测快一倍
/// （60 万次在 AI 的 Linux 上 1.6 秒 vs 3.4 秒，ADR-0022）。用 RFC 7914 的官方测试向量和
/// 栖钥用浏览器 WebCrypto 生成的备份核对过。
///
/// 60 万次要一两秒，**不要在界面线程上直接调用**，用 `Isolate.run`（`password_seal.dart` 已经这样做了）。
Uint8List pbkdf2HmacSha256({
  required List<int> password,
  required List<int> salt,
  required int iterations,
  int length = 32,
}) {
  if (iterations < 1) {
    throw ArgumentError.value(iterations, 'iterations', '至少 1 次');
  }
  if (length < 1) throw ArgumentError.value(length, 'length', '至少 1 字节');

  final hmac = Hmac(sha256, password);
  const blockSize = 32; // SHA-256 的输出长度
  final out = Uint8List(length);
  final blocks = (length + blockSize - 1) ~/ blockSize;

  for (var block = 1; block <= blocks; block++) {
    // U1 = HMAC(P, S || INT(block))，INT 是 4 字节大端
    final first = Uint8List(salt.length + 4)
      ..setAll(0, salt)
      ..[salt.length] = block >> 24
      ..[salt.length + 1] = block >> 16
      ..[salt.length + 2] = block >> 8
      ..[salt.length + 3] = block;
    var u = hmac.convert(first).bytes;
    final t = Uint8List.fromList(u);
    // T = U1 ^ U2 ^ … ^ Uc，Uj = HMAC(P, Uj-1)
    for (var i = 1; i < iterations; i++) {
      u = hmac.convert(u).bytes;
      for (var j = 0; j < blockSize; j++) {
        t[j] ^= u[j];
      }
    }
    final offset = (block - 1) * blockSize;
    final take = length - offset < blockSize ? length - offset : blockSize;
    out.setRange(offset, offset + take, t);
  }
  return out;
}
