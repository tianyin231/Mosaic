import 'dart:typed_data';

import 'package:mosaic/core/services/secure/key_store.dart';

/// 测试用的系统安全存储：放在内存里，可以让它出错。
class MemoryKeyStore implements KeyStore {
  final Map<String, Uint8List> values = {};

  /// 为 true 时读、写都抛 [KeyStoreException]（系统存储坏了）
  bool failReads = false;
  bool failWrites = false;

  /// 为 true 时读会报错，直到删一次（安卓从备份恢复了解不开的旧钥匙）
  bool brokenUntilDeleted = false;

  /// 这些名字删不掉（抛 [KeyStoreException]），别的照常
  final Set<String> failDeletesOf = {};

  int writes = 0;
  int deletes = 0;

  @override
  Future<Uint8List?> read(String name) async {
    if (failReads || brokenUntilDeleted) {
      throw const KeyStoreException('测试：读不出');
    }
    final v = values[name];
    return v == null ? null : Uint8List.fromList(v);
  }

  @override
  Future<void> write(String name, Uint8List key) async {
    if (failWrites) throw const KeyStoreException('测试：存不进');
    writes++;
    values[name] = Uint8List.fromList(key);
  }

  @override
  Future<void> delete(String name) async {
    if (failWrites || failDeletesOf.contains(name)) {
      throw const KeyStoreException('测试：删不掉');
    }
    deletes++;
    brokenUntilDeleted = false;
    values.remove(name);
  }
}
