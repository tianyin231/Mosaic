import 'dart:convert';

import 'package:mosaic/core/services/secure/aes_gcm.dart';
import 'package:mosaic/core/services/secure/password_seal.dart';
import 'package:mosaic/modules/authenticator/domain/vault_data.dart';
import 'package:mosaic/modules/authenticator/domain/vault_entry.dart';
import 'package:mosaic/modules/authenticator/domain/vault_import.dart';

/// Mosaic 加密备份（模块说明 5.3 节）：
/// `{"format":"mosaic-passwords","version":1,"kdf":"PBKDF2-SHA256","iterations":600000,"salt":…,"iv":…,"data":…}`，
/// `data` 解开是 `{"schema":1,"entries":[…]}`。和栖钥的加密备份同一个做法，只是 `format` 不一样。
abstract final class MosaicBackup {
  static const format = 'mosaic-passwords';
  static const version = 1;

  /// 文件名，比如 `Mosaic 密码备份 2026-12-05.json`。[day] 用本地时间
  static String fileName(DateTime day) {
    String two(int n) => n.toString().padLeft(2, '0');
    return 'Mosaic 密码备份 ${day.year}-${two(day.month)}-${two(day.day)}.json';
  }

  /// 把没删的条目（「最近删除」里的不带）用 [password] 加密成备份文件的内容。
  /// PBKDF2 在后台 isolate 里算，界面不卡
  static Future<List<int>> export(
    VaultData data,
    String password, {
    int iterations = defaultPbkdf2Iterations,
  }) async {
    final plain = utf8.encode(
      jsonEncode({
        'schema': currentVaultSchema,
        'entries': [for (final e in data.active) e.toJson()],
      }),
    );
    final sealed = await sealWithPassword(
      format: format,
      version: version,
      password: password,
      plaintext: plain,
      iterations: iterations,
    );
    return utf8.encode(
      const JsonEncoder.withIndent('  ').convert(sealed.toJson()),
    );
  }

  /// [json] 是不是 Mosaic 加密备份：`format` 不是 [format] 时返回 null（交给别的格式试）；
  /// 是，但版本不认识、字段坏了，抛 [ImportException]
  static PasswordSealed? recognize(Object? json) {
    if (json is! Map || json['format'] != format) return null;
    if (json['version'] != version) {
      throw const ImportException(ImportProblem.unknownVersion);
    }
    try {
      return PasswordSealed.fromJson(json);
    } on FormatException {
      throw const ImportException(ImportProblem.damaged);
    }
  }

  /// 读选好的文件：是 Mosaic 加密备份就返回它（还没解开）；不是 JSON、不是这个格式抛
  /// [ImportException]（[ImportProblem.notRecognized]）。P6-6b 加了栖钥等格式后改成先认格式再分派
  static PasswordSealed fromFile(List<int> bytes) {
    if (bytes.length > maxImportFileBytes) {
      throw const ImportException(ImportProblem.tooLarge);
    }
    final Object? json;
    try {
      json = jsonDecode(utf8.decode(bytes));
    } on FormatException {
      throw const ImportException(ImportProblem.notRecognized);
    }
    return recognize(json) ??
        (throw const ImportException(ImportProblem.notRecognized));
  }

  /// 用 [password] 解开，返回里面没删的条目。密码不对（或者文件被改过）、内容不对、
  /// 更新版本的 Mosaic 做的，都抛 [ImportException]
  static Future<List<VaultEntry>> open(
    PasswordSealed sealed,
    String password,
  ) async {
    final List<int> plain;
    try {
      plain = await openWithPassword(sealed, password);
    } on DecryptFailure {
      throw const ImportException(ImportProblem.wrongPassword);
    }
    try {
      // 旧版本的 Mosaic 做的备份：和保险库一样先迁移到现在的格式（铁律 6）
      final migrated = migrateVaultJson(jsonDecode(utf8.decode(plain)));
      return VaultData.fromJson(migrated.json).active.toList();
    } on VaultTooNewException {
      throw const ImportException(ImportProblem.tooNew);
    } on FormatException {
      throw const ImportException(ImportProblem.damaged);
    } on VaultFormatException {
      throw const ImportException(ImportProblem.damaged);
    }
  }
}
