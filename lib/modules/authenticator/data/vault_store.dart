import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:logging/logging.dart';
import 'package:mosaic/core/services/secure/aes_gcm.dart';
import 'package:mosaic/core/services/secure/encrypted_file.dart';
import 'package:mosaic/core/services/secure/key_store.dart';
import 'package:mosaic/core/services/secure/secure_random.dart';
import 'package:mosaic/modules/authenticator/domain/vault_data.dart';
import 'package:mosaic/modules/authenticator/domain/vault_entry.dart';

/// 保险库打不开的原因。界面按它说明情况、给出能做的事（P6-4）。**这些情况下都不能写**，免得把还有救的文件盖掉
enum VaultProblem {
  /// 有保险库文件，系统里却没有钥匙（重装了系统、清除了 App 数据）。只能用加密备份恢复，或者「重新开始」
  keyMissing,

  /// 钥匙在，文件（连同上一版）却解不开：钥匙不对，或者文件坏了
  unreadable,

  /// 解开了，内容却不对（不该发生，多半是 bug）
  damaged,

  /// 更新版本的 App 存的，这个版本读不懂
  tooNew,

  /// 系统安全存储出错了（读钥匙时报错）。可以重试
  keyStoreFailed,
}

/// [VaultStore.load] 的结果：要么有数据，要么有 [problem]。
class VaultLoad {
  const VaultLoad.ready(VaultData this.data, {this.recovered = false})
    : problem = null;

  const VaultLoad.failed(VaultProblem this.problem)
    : data = null,
      recovered = false;

  final VaultData? data;
  final VaultProblem? problem;

  /// 正本坏了，用的是上一版：最后一次改动可能没存上，界面要告诉用户
  final bool recovered;
}

/// 密码模块的保险库：`<模块数据目录>/vault.bin`，钥匙在系统安全存储里（ADR-0021，模块说明 5.2 节）。
///
/// 用法：先 [load]，成功了才能 [save]；打不开时（[VaultProblem]）一直不能写，
/// 除非用户选「重新开始」（[setAsideUnreadable]）。
/// 写是排队的：连着改几次，按顺序一次一次写。
///
/// **日志里只有条数和出错的种类**，没有任何条目内容。
class VaultStore {
  VaultStore({required Directory dir, required this._keys, required this._log})
    : _dir = dir,
      _file = EncryptedFile(
        File('${dir.path}${Platform.pathSeparator}$fileName'),
        format: fileFormat,
      );

  /// 系统安全存储里钥匙的名字
  static const String keyName = 'authenticator.vaultKey';

  /// 系统安全存储里访问密码校验值的名字（P6-9，`domain/access_password.dart`）
  static const String accessPasswordKeyName = 'authenticator.accessPassword';
  static const String fileName = 'vault.bin';
  static const String fileFormat = 'mosaic-vault';

  final Directory _dir;
  final KeyStore _keys;
  final Logger _log;
  final EncryptedFile _file;

  Uint8List? _key;
  bool _writable = false;
  Future<void> _queue = Future<void>.value();

  /// 读保险库。还没存过时是空的（钥匙等第一次存的时候再建）。
  Future<VaultLoad> load() async {
    await _queue; // 等还没写完的写完
    _writable = false;
    _key = null;
    if (!await _file.exists()) {
      _writable = true;
      _log.info('保险库还没有存过');
      return const VaultLoad.ready(VaultData());
    }

    final Uint8List? key;
    try {
      key = await _keys.read(keyName);
    } on KeyStoreException catch (e) {
      _log.warning('读不出保险库的钥匙：$e');
      return const VaultLoad.failed(VaultProblem.keyStoreFailed);
    }
    if (key == null) {
      _log.warning('有保险库文件，系统里却没有钥匙');
      return const VaultLoad.failed(VaultProblem.keyMissing);
    }
    if (key.length != aesKeyLength) {
      _log.warning('系统里的钥匙长度不对');
      return const VaultLoad.failed(VaultProblem.unreadable);
    }

    final EncryptedFileContent content;
    try {
      content = (await _file.read(key))!;
    } on EncryptedFileUnreadable {
      _log.warning('保险库解不开（钥匙不对，或者文件坏了）');
      return const VaultLoad.failed(VaultProblem.unreadable);
    }

    final ({Map<String, Object?> json, int fromSchema}) migrated;
    final VaultData data;
    try {
      // utf8.decode、jsonDecode 的错误消息会带上原文的片段：不能记，只记种类
      migrated = migrateVaultJson(jsonDecode(utf8.decode(content.plaintext)));
      data = VaultData.fromJson(migrated.json);
    } on FormatException {
      _log.severe('保险库解开了，内容却不是 JSON');
      return const VaultLoad.failed(VaultProblem.damaged);
    } on VaultFormatException catch (e) {
      _log.severe('保险库的内容不对：${e.where}');
      return const VaultLoad.failed(VaultProblem.damaged);
    } on VaultTooNewException catch (e) {
      _log.warning('保险库是更新版本的 App 存的（schema ${e.schema}）');
      return const VaultLoad.failed(VaultProblem.tooNew);
    }

    _key = key;
    _writable = true;
    if (content.recovered) _log.warning('保险库的正本坏了，用的是上一版');
    if (migrated.fromSchema != currentVaultSchema) {
      // 迁移前留一份原样的（铁律 6），再按新格式存
      if (await _file.file.exists()) {
        await _file.file.copy(
          '${_file.file.path}.schema${migrated.fromSchema}',
        );
      }
      await save(data);
      _log.info('保险库从 schema ${migrated.fromSchema} 迁移到 $currentVaultSchema');
    }
    _log.info('保险库读好了：${data.entries.length} 条');
    return VaultLoad.ready(data, recovered: content.recovered);
  }

  /// 存 [data]（排队，按顺序写）。返回的 Future 在这一次写完时完成，写不进去时报错
  /// （钥匙存不进系统、磁盘满了……），界面要告诉用户。没读好（[load] 失败）时抛 [StateError]。
  Future<void> save(VaultData data) {
    if (!_writable) {
      throw StateError('保险库没有读好，不能写（免得盖掉打不开的文件）');
    }
    final text = jsonEncode(data.toJson());
    final write = _queue.then((_) => _write(text));
    // 排队用的这一份接住了错误：一定要记日志，不然没人知道（AGENTS「排队的 Future」）
    _queue = write.then<void>(
      (_) {},
      onError: (Object e) => _log.severe('保险库没存上：$e'),
    );
    return write;
  }

  /// 等排着队的写都写完（模块关掉、App 退出前）。
  Future<void> flush() => _queue;

  /// 访问密码的校验值（P6-9）；没设时是 null。系统存储出错时抛 [KeyStoreException]
  Future<Uint8List?> readAccessPassword() => _keys.read(accessPasswordKeyName);

  Future<void> writeAccessPassword(Uint8List bytes) =>
      _keys.write(accessPasswordKeyName, bytes);

  Future<void> deleteAccessPassword() => _keys.delete(accessPasswordKeyName);

  /// 忘了访问密码时「清空重来」（P6-9）：删掉保险库的文件（正本、上一版……）和钥匙，**最后**删访问密码
  /// （中途出错时还锁着，不会变成「没清空、也没锁」）。之后保险库是空的，可以写。
  Future<void> wipe() async {
    await _queue;
    await _file.delete();
    await _keys.delete(keyName);
    _key = null;
    _writable = true;
    await _keys.delete(accessPasswordKeyName);
    _log.warning('忘了访问密码：保险库清空了');
  }

  /// 打不开时「重新开始」：旧文件改名成 `vault.bin.unreadable-<时间>…` 留着（钥匙找回来了还能救），
  /// 删掉系统里的钥匙。之后保险库是空的，可以写。
  Future<void> setAsideUnreadable(DateTime now) async {
    await _queue;
    final stamp = now
        .toUtc()
        .toIso8601String()
        .replaceAll(RegExp('[^0-9]'), '')
        .substring(0, 14);
    await _file.setAside('.unreadable-$stamp');
    await _keys.delete(keyName);
    _key = null;
    _writable = true;
    _log.warning('打不开的保险库已经改名留着，重新开始');
  }

  Future<void> _write(String text) async {
    await _dir.create(recursive: true);
    final key = _key ?? await _createKey();
    await _file.write(key, utf8.encode(text));
  }

  /// 第一次存：建一把新钥匙放进系统。系统里已经有一把（以前用过、文件被删了）就接着用；
  /// 读的时候报错（比如安卓从备份恢复了解不开的旧钥匙）就删掉重建——没有文件，不会丢东西。
  Future<Uint8List> _createKey() async {
    Uint8List? existing;
    try {
      existing = await _keys.read(keyName);
    } on KeyStoreException catch (e) {
      _log.warning('系统里旧的钥匙读不出，删掉重建：$e');
      await _keys.delete(keyName);
    }
    if (existing != null && existing.length == aesKeyLength) {
      return _key = existing;
    }
    final key = secureRandomBytes(aesKeyLength);
    await _keys.write(keyName, key);
    // 读回来对一下：存进去的和读出来的不一样，以后就打不开了，宁可现在报错
    final back = await _keys.read(keyName);
    if (back == null || !_sameBytes(back, key)) {
      throw const KeyStoreException('存进去的钥匙读回来不一样');
    }
    _log.info('建了新的保险库钥匙');
    return _key = key;
  }
}

bool _sameBytes(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
