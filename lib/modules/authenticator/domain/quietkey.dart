import 'dart:convert';

import 'package:mosaic/core/services/secure/aes_gcm.dart';
import 'package:mosaic/core/services/secure/password_seal.dart';
import 'package:mosaic/modules/authenticator/domain/otp_problem.dart';
import 'package:mosaic/modules/authenticator/domain/otp_uri.dart';
import 'package:mosaic/modules/authenticator/domain/totp.dart';
import 'package:mosaic/modules/authenticator/domain/vault_entry.dart';
import 'package:mosaic/modules/authenticator/domain/vault_import.dart';

/// 从别的 App 读出来的一个账号（还没变成条目，没有 id）
class ImportedAccount {
  const ImportedAccount({
    required this.otp,
    this.title = '',
    this.username = '',
    this.group = '',
    this.favorite = false,
  });

  final String title;
  final String username;
  final OtpParams? otp;
  final String group;
  final bool favorite;

  VaultEntry toEntry(String id, DateTime now) => VaultEntry(
    id: id,
    createdAt: now,
    updatedAt: now,
    title: title,
    username: username,
    otp: otp,
    group: group,
    favorite: favorite,
  );
}

/// 栖钥 QuietKey 的格式（模块说明 5.4 节）。读的规则照栖钥 `core.mjs`（提交 2fbd2bc）的
/// `parseInput`、`normalizeAccount`、`parseUri`、`decryptVault`；写的照 `serializeAccounts`、
/// `encryptVault`。和栖钥不一样的地方：
///
/// - 没写分组时栖钥填「个人」，这里留空（导入时按合并规则 5 写成「栖钥」）
/// - 没写服务名时栖钥填「未命名服务」，这里留空（界面显示「未命名」）
/// - 不截短名称、账号、分组
/// - CSV 里位数、周期写的是空的，当成没写（栖钥会报错）
/// - 报错的行号是文件里真正的行号（栖钥数的是去掉空行后的第几行）
/// - CSV 里「常用」写 `false`、`0` 当成不是常用（栖钥只要不是空的都当成是）
/// - 读加密备份时不限定 60 万次（栖钥只认 60 万次；导出给栖钥的一定是 60 万次）
abstract final class QuietKey {
  static const format = 'quietkey';
  static const version = 1;

  /// 栖钥只认 60 万次的加密备份
  static const iterations = 600000;

  /// 一次最多几个账号（和栖钥一样）
  static const maxAccounts = maxImportEntries;

  /// [json] 是不是栖钥加密备份：`format` 不是 `quietkey` 返回 null；是，但版本、字段不对抛 [ImportException]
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

  /// 用栖钥的主密码解开加密备份
  static Future<List<ImportedAccount>> open(
    PasswordSealed sealed,
    String password,
  ) async {
    final List<int> plain;
    try {
      plain = await openWithPassword(sealed, password);
    } on DecryptFailure {
      throw const ImportException(ImportProblem.wrongPassword);
    }
    final Object? rows;
    try {
      rows = jsonDecode(utf8.decode(plain));
    } on FormatException {
      throw const ImportException(ImportProblem.damaged);
    }
    if (rows is! List) throw const ImportException(ImportProblem.damaged);
    return readAccounts(rows);
  }

  /// 明文账号：账号数组，或者 `{"accounts":[…]}`。不是这两种样子返回 null
  static List<ImportedAccount>? readPlainJson(Object? json) {
    final rows = json is List
        ? json
        : json is Map && json['accounts'] is List
        ? json['accounts'] as List
        : null;
    return rows == null ? null : readAccounts(rows);
  }

  /// 一组账号（JSON 里的对象）。哪个不对抛 [ImportProblem.badAccount]（第几个）
  static List<ImportedAccount> readAccounts(List<Object?> rows) {
    if (rows.length > maxAccounts) {
      throw const ImportException(ImportProblem.tooMany);
    }
    return [
      for (var i = 0; i < rows.length; i++)
        _guard(
          () => _account(rows[i]),
          (problem, otp) => ImportException(
            ImportProblem.badAccount,
            position: i + 1,
            lineProblem: problem,
            otpProblem: otp,
          ),
        ),
    ];
  }

  /// 一行一个的文字：验证链接（`otpauth://totp/…`）、CSV（有表头的按字段名，没有的按
  /// `服务名称,账号,密钥`）、原始密钥，可以混着写。[newName] 给原始密钥起名
  /// （null = 只有一个，`n` = 第几个），界面传「新账号」「新账号 n」进来（`domain/` 里不放界面文字）。
  ///
  /// 哪一行不对就整份都不导入，抛 [ImportProblem.badLine]（带行号）
  static List<ImportedAccount> readLines(
    String text, {
    required String Function(int? n) newName,
  }) {
    final lines = <(int, String)>[];
    final all = text.split(RegExp(r'\r?\n'));
    for (var i = 0; i < all.length; i++) {
      final line = all[i].trim();
      if (line.isNotEmpty) lines.add((i + 1, line));
    }
    if (lines.isEmpty) throw const ImportException(ImportProblem.empty);

    List<String>? header;
    final first = lines.first.$2;
    if (first.toLowerCase().contains('secret') &&
        !first.startsWith('otpauth:')) {
      final (no, line) = lines.removeAt(0);
      header = _guard(
        () => [for (final f in _csvLine(line)) f.toLowerCase()],
        (problem, otp) => ImportException(
          ImportProblem.badLine,
          position: no,
          lineProblem: problem,
          otpProblem: otp,
        ),
      );
    }
    if (lines.length > maxAccounts) {
      throw const ImportException(ImportProblem.tooMany);
    }
    final single = lines.length == 1;
    return [
      for (var i = 0; i < lines.length; i++)
        _guard(
          () => _line(lines[i].$2, header, single ? null : i + 1, newName),
          (problem, otp) => ImportException(
            ImportProblem.badLine,
            position: lines[i].$1,
            lineProblem: problem,
            otpProblem: otp,
          ),
        ),
    ];
  }

  static ImportedAccount _line(
    String line,
    List<String>? header,
    int? n,
    String Function(int? n) newName,
  ) {
    if (line.startsWith('otpauth:') || line.startsWith('otpauth-migration:')) {
      final uri = parseOtpUri(line);
      return ImportedAccount(
        otp: uri.otp,
        title: uri.issuer,
        username: uri.account,
      );
    }
    if (line.contains(',')) {
      final values = _csvLine(line);
      if (header != null) {
        return _account({
          for (var j = 0; j < header.length; j++)
            header[j]: j < values.length ? values[j] : null,
        });
      }
      if (values.length != 3) {
        throw const _LineError(ImportLineProblem.csvColumns);
      }
      return _account({
        'issuer': values[0],
        'account': values[1],
        'secret': values[2],
      });
    }
    return ImportedAccount(
      otp: OtpParams(secret: line),
      title: newName(n),
    );
  }

  /// 栖钥的 `normalizeAccount`
  static ImportedAccount _account(Object? row) {
    if (row is! Map) throw const _LineError(ImportLineProblem.notAccount);
    String text(Object? v) => v == null ? '' : v.toString().trim();

    final type = text(row['type']);
    if (type.isNotEmpty && type.toLowerCase() != 'totp') {
      throw const _LineError(ImportLineProblem.notTotp);
    }
    final algorithmText = text(row['algorithm']);
    final algorithm = algorithmText.isEmpty
        ? OtpAlgorithm.sha1
        : OtpAlgorithm.parse(algorithmText);
    if (algorithm == null) {
      throw const OtpFormatException(OtpProblem.unsupportedAlgorithm);
    }
    int number(Object? v, int fallback, OtpProblem problem) {
      if (v is int) return v;
      final s = text(v);
      if (s.isEmpty) return fallback;
      final d = num.tryParse(s);
      if (d == null || d != d.roundToDouble()) {
        throw OtpFormatException(problem);
      }
      return d.toInt();
    }

    final otp = OtpParams(
      secret: text(row['secret']),
      algorithm: algorithm,
      digits: number(row['digits'], 6, OtpProblem.unsupportedDigits),
      period: number(row['period'], 30, OtpProblem.unsupportedPeriod),
    );
    final account = text(row['account']);
    final favorite = row['favorite'];
    return ImportedAccount(
      otp: otp,
      title: text(row['issuer']),
      username: account.isNotEmpty ? account : text(row['name']),
      group: text(row['group']),
      favorite:
          favorite == true ||
          (favorite is String &&
              (favorite.toLowerCase() == 'true' || favorite == '1')),
    );
  }

  /// 栖钥的 `csvLine`：逗号分隔，双引号里的逗号不算，`""` 是一个引号；每格去掉前后空白
  static List<String> _csvLine(String line) {
    final fields = <String>[];
    final current = StringBuffer();
    var quoted = false;
    for (var i = 0; i < line.length; i++) {
      final c = line[i];
      if (c == '"') {
        if (quoted && i + 1 < line.length && line[i + 1] == '"') {
          current.write('"');
          i++;
        } else {
          quoted = !quoted;
        }
      } else if (c == ',' && !quoted) {
        fields.add(current.toString().trim());
        current.clear();
      } else {
        current.write(c);
      }
    }
    if (quoted) throw const _LineError(ImportLineProblem.csvQuote);
    fields.add(current.toString().trim());
    return fields;
  }

  static T _guard<T>(
    T Function() read,
    ImportException Function(ImportLineProblem?, OtpProblem?) fail,
  ) {
    try {
      return read();
    } on _LineError catch (e) {
      throw fail(e.problem, null);
    } on OtpFormatException catch (e) {
      throw fail(null, e.problem);
    }
  }

  // ---- 导出 ----

  /// 栖钥账号的样子（不带 id）。只要有验证码的
  static List<Map<String, Object>> accountsOf(Iterable<VaultEntry> entries) => [
    for (final e in entries)
      if (e.otp case final otp?)
        {
          'issuer': e.title,
          'account': e.username,
          'secret': otp.secret,
          'algorithm': otp.algorithm.label,
          'digits': otp.digits,
          'period': otp.period,
          'group': e.group,
          'favorite': e.favorite,
        },
  ];

  /// 栖钥加密备份（只带有验证码的）。到栖钥里「合并导入」，输入这次的 [password]
  static Future<List<int>> exportEncrypted(
    Iterable<VaultEntry> entries,
    String password, {
    int iterations = QuietKey.iterations,
  }) async {
    final sealed = await sealWithPassword(
      format: format,
      version: version,
      password: password,
      plaintext: utf8.encode(jsonEncode(accountsOf(entries))),
      iterations: iterations,
    );
    return utf8.encode(
      const JsonEncoder.withIndent('  ').convert(sealed.toJson()),
    );
  }

  /// 验证链接，每行一个（只带有验证码的），和栖钥 `serializeAccounts(…, 'uri')` 一个字都不差
  static String exportUris(Iterable<VaultEntry> entries) {
    final rows = accountsOf(entries);
    if (rows.isEmpty) return '';
    final lines = [
      for (final a in rows)
        'otpauth://totp/${_component('${a['issuer']}')}:'
            '${_component('${a['account']}')}?'
            '${[
              for (final k in const ['secret', 'issuer', 'algorithm', 'digits', 'period']) '$k=${_formValue('${a[k]}')}',
            ].join('&')}',
    ];
    return '${lines.join('\n')}\n';
  }

  /// JS 的 `encodeURIComponent`：这些不编码 `A–Z a–z 0–9 - _ . ! ~ * ' ( )`
  static String _component(String s) => _percent(s, "-_.!~*'()", space: '%20');

  /// JS 的 `URLSearchParams`（表单编码）：这些不编码 `A–Z a–z 0–9 * - . _`，空格写成 `+`
  static String _formValue(String s) => _percent(s, '*-._', space: '+');

  static String _percent(String s, String keep, {required String space}) {
    final out = StringBuffer();
    for (final b in utf8.encode(s)) {
      final c = String.fromCharCode(b);
      final alnum =
          (b >= 0x30 && b <= 0x39) ||
          (b >= 0x41 && b <= 0x5a) ||
          (b >= 0x61 && b <= 0x7a);
      if (alnum || keep.contains(c) && b < 0x80) {
        out.write(c);
      } else if (b == 0x20) {
        out.write(space);
      } else {
        out.write('%${b.toRadixString(16).toUpperCase().padLeft(2, '0')}');
      }
    }
    return out.toString();
  }
}

class _LineError implements Exception {
  const _LineError(this.problem);

  final ImportLineProblem problem;
}
