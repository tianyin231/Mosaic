import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// 系统安全存储出错了（读不出、写不进）。不带钥匙的内容。
class KeyStoreException implements Exception {
  const KeyStoreException(this.message);

  final String message;

  @override
  String toString() => 'KeyStoreException: $message';
}

/// 放在系统安全存储里的钥匙（ADR-0021、ADR-0022）：Windows 用 DPAPI（只有当前 Windows 用户能解开），
/// 安卓用 Keystore。钥匙不和加密的文件放在一起，文件被拷走也打不开。
///
/// 测试里用内存版代替（`test/helpers/memory_key_store.dart`）：测试环境没有系统插件。
abstract interface class KeyStore {
  /// 读钥匙，没有时返回 null。系统存储出错时抛 [KeyStoreException]
  Future<Uint8List?> read(String name);

  /// 存钥匙（已有的会被换掉）。出错时抛 [KeyStoreException]
  Future<void> write(String name, Uint8List key);

  /// 删掉钥匙，本来就没有也不报错。出错时抛 [KeyStoreException]
  Future<void> delete(String name);
}

/// 真正的系统安全存储（`flutter_secure_storage`）。钥匙按 base64 存成文字。
class SystemKeyStore implements KeyStore {
  const SystemKeyStore([this._storage = const FlutterSecureStorage()]);

  final FlutterSecureStorage _storage;

  @override
  Future<Uint8List?> read(String name) async {
    final String? text;
    try {
      text = await _storage.read(key: name);
    } on Exception catch (e) {
      throw KeyStoreException('读不出 $name：${_describe(e)}');
    }
    if (text == null) return null;
    try {
      return base64.decode(text);
    } on FormatException {
      throw KeyStoreException('$name 的内容不对');
    }
  }

  @override
  Future<void> write(String name, Uint8List key) async {
    try {
      await _storage.write(key: name, value: base64.encode(key));
    } on Exception catch (e) {
      throw KeyStoreException('存不进 $name：${_describe(e)}');
    }
  }

  @override
  Future<void> delete(String name) async {
    try {
      await _storage.delete(key: name);
    } on Exception catch (e) {
      throw KeyStoreException('删不掉 $name：${_describe(e)}');
    }
  }
}

// 只带错误的种类和代码，不带插件给的详细文字（以防里面有内容）
String _describe(Exception e) => e is PlatformException
    ? 'PlatformException(${e.code})'
    : '${e.runtimeType}';
