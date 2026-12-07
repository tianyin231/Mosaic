import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:mosaic/core/services/secure/aes_gcm.dart';
import 'package:mosaic/core/services/secure/secure_random.dart';

/// 加密文件读不出来：钥匙不对，或者文件（连同上一版）都坏了。不会读出半份。
class EncryptedFileUnreadable implements Exception {
  const EncryptedFileUnreadable();

  @override
  String toString() => 'EncryptedFileUnreadable';
}

/// 读出来的内容，以及是从哪一份读的。
class EncryptedFileContent {
  const EncryptedFileContent(this.plaintext, {required this.recovered});

  final Uint8List plaintext;

  /// 正本读不出来，用的是上一版（`.bak`）。最后一次改动可能没了，界面要告诉用户
  final bool recovered;
}

/// 用一把钥匙加密的文件（密码模块的 `vault.bin`，ADR-0021）。
///
/// 文件内容是 `{"format":…,"version":1,"iv":…,"data":…}`，`data` 是 AES-256-GCM 的「密文 + 标签」，
/// 每次写都换新的随机 IV。
///
/// **写的时候不会坏**：先写 `<文件>.tmp`（写完刷到磁盘），再把正本改名成 `<文件>.bak`（上一版），
/// 最后把 `.tmp` 改名成正本。任何一步断电，读的时候都能找回一份完整的：
/// - 正本能读 → 用正本
/// - 没有正本（换名换到一半）→ 用 `.tmp`（完整的才算，GCM 标签对不上就是没写完）
/// - 都不行 → 用 `.bak`，[EncryptedFileContent.recovered] 为 true
///
/// 正本坏了、用 `.bak` 恢复时，下一次写**不会**把坏的正本换成 `.bak`（那样会把好的上一版盖掉），
/// 坏的正本改名成 `<文件>.broken` 留着。
class EncryptedFile {
  EncryptedFile(this.file, {required this.format});

  /// 正本
  final File file;

  /// 文件里的 `format`，读的时候对不上就当成读不出来
  final String format;

  static const int _version = 1;

  File get _tmp => File('${file.path}.tmp');
  File get _bak => File('${file.path}.bak');
  File get _broken => File('${file.path}.broken');

  // 上一次读的结果：正本是不是好的。没读过时按「好的」处理（写的时候照常换成 .bak）
  bool _mainIsGood = true;

  /// 正本、`.tmp`、`.bak` 有没有任何一份。都没有 = 还没存过
  Future<bool> exists() async =>
      await file.exists() || await _tmp.exists() || await _bak.exists();

  /// 用 [key] 读。一份都没有时返回 null；有但一份都解不开时抛 [EncryptedFileUnreadable]。
  Future<EncryptedFileContent?> read(Uint8List key) async {
    if (!await exists()) return null;
    final main = await _tryRead(file, key);
    if (main != null) {
      _mainIsGood = true;
      return EncryptedFileContent(main, recovered: false);
    }
    final mainExists = await file.exists();
    _mainIsGood = !mainExists;
    if (!mainExists) {
      // 换名换到一半：.tmp 是刚写完的新版
      final tmp = await _tryRead(_tmp, key);
      if (tmp != null) return EncryptedFileContent(tmp, recovered: false);
    }
    final bak = await _tryRead(_bak, key);
    if (bak != null) return EncryptedFileContent(bak, recovered: true);
    throw const EncryptedFileUnreadable();
  }

  /// 用 [key] 加密 [plaintext] 写进去（步骤见类的说明）。
  Future<void> write(Uint8List key, List<int> plaintext) async {
    final iv = secureRandomBytes(aesGcmIvLength);
    final sealed = aesGcmSeal(key: key, iv: iv, plaintext: plaintext);
    final text = jsonEncode({
      'format': format,
      'version': _version,
      'iv': base64.encode(iv),
      'data': base64.encode(sealed),
    });
    await file.parent.create(recursive: true);
    await _tmp.writeAsString(text, flush: true);
    if (await file.exists()) {
      // 「目标已经存在时先删掉」是 rename 写明了的行为（Windows 上也是）
      await file.rename(_mainIsGood ? _bak.path : _broken.path);
    }
    await _tmp.rename(file.path);
    _mainIsGood = true;
  }

  /// 把正本、`.tmp`、`.bak` 都改名成 `<文件><suffix>…`，留着不删（钥匙丢了、用户选「重新开始」时用）。
  Future<void> setAside(String suffix) async {
    for (final f in [file, _tmp, _bak]) {
      if (await f.exists()) {
        final name = f.path.substring(file.path.length); // ''、'.tmp'、'.bak'
        await f.rename('${file.path}$suffix$name');
      }
    }
    _mainIsGood = true;
  }

  /// 删掉正本、`.tmp`、`.bak`、`.broken`（密码模块忘了访问密码、「清空重来」时用）。之后算没存过
  Future<void> delete() async {
    for (final f in [file, _tmp, _bak, _broken]) {
      if (await f.exists()) await f.delete();
    }
    _mainIsGood = true;
  }

  Future<Uint8List?> _tryRead(File f, Uint8List key) async {
    if (!await f.exists()) return null;
    try {
      final json = jsonDecode(await f.readAsString());
      if (json is! Map ||
          json['format'] != format ||
          json['version'] != _version) {
        return null;
      }
      final ivText = json['iv'];
      final dataText = json['data'];
      if (ivText is! String || dataText is! String) return null;
      final iv = base64.decode(ivText);
      if (iv.length != aesGcmIvLength) return null;
      return aesGcmOpen(key: key, iv: iv, sealed: base64.decode(dataText));
    } on DecryptFailure {
      return null;
    } on FormatException {
      return null; // 不是 JSON、不是 base64：写到一半或者坏了
    } on FileSystemException {
      return null; // 读不了（不是 UTF-8、被占用）：当成这一份坏了，换下一份
    }
  }
}
