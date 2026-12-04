import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:cryptography/dart.dart';

/// 解不开：钥匙（或口令）不对，或者密文被改过。两种情况 AES-GCM 分不出来，也不该分出来。
class DecryptFailure implements Exception {
  const DecryptFailure();

  @override
  String toString() => 'DecryptFailure: 钥匙不对，或者数据被改过';
}

/// AES-256-GCM 的钥匙长度（字节）。
const int aesKeyLength = 32;

/// AES-GCM 的 IV（nonce）长度（字节）。**同一把钥匙下每次加密都要换一个新的随机 IV**。
const int aesGcmIvLength = 12;

/// 认证标签的长度（字节），接在密文后面。
const int aesGcmTagLength = 16;

// 纯 Dart 的实现（ADR-0022）：不依赖平台，能在后台 isolate 里同步调用
final DartAesGcm _aes = DartAesGcm.with256bits();

/// AES-256-GCM 加密。返回「密文 + 16 字节标签」连在一起，和浏览器 WebCrypto 的输出一样
/// （栖钥的备份就是这个格式）。
Uint8List aesGcmSeal({
  required List<int> key,
  required List<int> iv,
  required List<int> plaintext,
}) {
  _checkLengths(key, iv);
  final box = _aes.encryptSync(
    plaintext,
    secretKeyData: SecretKeyData(key),
    nonce: iv,
  );
  final out = Uint8List(box.cipherText.length + aesGcmTagLength)
    ..setAll(0, box.cipherText)
    ..setAll(box.cipherText.length, box.mac.bytes);
  return out;
}

/// AES-256-GCM 解密 [sealed]（「密文 + 16 字节标签」）。
///
/// 钥匙不对、密文或标签被改过都抛 [DecryptFailure]，**不会返回半份数据**。
Uint8List aesGcmOpen({
  required List<int> key,
  required List<int> iv,
  required List<int> sealed,
}) {
  _checkLengths(key, iv);
  if (sealed.length < aesGcmTagLength) throw const DecryptFailure();
  final split = sealed.length - aesGcmTagLength;
  final box = SecretBox(
    sealed.sublist(0, split),
    nonce: iv,
    mac: Mac(sealed.sublist(split)),
  );
  try {
    return Uint8List.fromList(
      _aes.decryptSync(box, secretKeyData: SecretKeyData(key)),
    );
  } on SecretBoxAuthenticationError {
    throw const DecryptFailure();
  }
}

void _checkLengths(List<int> key, List<int> iv) {
  if (key.length != aesKeyLength) {
    throw ArgumentError.value(key.length, 'key', '要 $aesKeyLength 字节');
  }
  if (iv.length != aesGcmIvLength) {
    throw ArgumentError.value(iv.length, 'iv', '要 $aesGcmIvLength 字节');
  }
}
