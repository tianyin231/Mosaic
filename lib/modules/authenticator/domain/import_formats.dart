import 'dart:convert';

import 'package:mosaic/core/services/secure/password_seal.dart';
import 'package:mosaic/modules/authenticator/domain/browser_csv.dart';
import 'package:mosaic/modules/authenticator/domain/mosaic_backup.dart';
import 'package:mosaic/modules/authenticator/domain/quietkey.dart';
import 'package:mosaic/modules/authenticator/domain/vault_entry.dart';
import 'package:mosaic/modules/authenticator/domain/vault_import.dart';

/// 从哪里来的（决定要什么密码、导入后没有分组的写成什么）
enum ImportSource {
  /// Mosaic 自己的加密备份：恢复，原样放回来
  mosaicBackup,

  /// 栖钥的五种格式
  quietKey,

  /// 浏览器的密码 CSV：Chrome（文件名里有 chrome）
  chrome,

  /// Edge（和 Chrome 一样的表头，文件名里有 edge）
  edge,

  /// Firefox（表头认得出）
  firefox,

  /// Chrome、Edge 那样的表头，但文件名看不出是哪家（粘贴的、改过名的）
  browser;

  /// 浏览器的密码：按合并规则 3 比网址、用户名、密码；导入后提醒删掉明文的 CSV
  bool get isBrowser => switch (this) {
    chrome || edge || firefox || browser => true,
    mosaicBackup || quietKey => false,
  };
}

/// 认出来的要导入的东西
sealed class DetectedImport {
  const DetectedImport(this.source);

  final ImportSource source;
}

/// 加密的：要先输密码（[openSealedImport]）
final class SealedImport extends DetectedImport {
  const SealedImport(super.source, this.sealed);

  final PasswordSealed sealed;
}

/// 明文的：直接是条目
final class PlainImport extends DetectedImport {
  const PlainImport(super.source, this.entries);

  final List<VaultEntry> entries;
}

/// 变成条目要用的：新 id、现在的时间、原始密钥的名字（界面文字由界面传进来）
class ImportContext {
  const ImportContext({
    required this.newId,
    required this.now,
    required this.newName,
  });

  final String Function() newId;
  final DateTime now;

  /// 原始密钥没有名字：null = 只有一个（「新账号」），n = 第几个（「新账号 n」）
  final String Function(int? n) newName;

  List<VaultEntry> entriesOf(List<ImportedAccount> accounts) => [
    for (final a in accounts) a.toEntry(newId(), now),
  ];

  List<VaultEntry> loginsOf(List<BrowserLogin> logins) => [
    for (final l in logins) l.toEntry(newId(), now),
  ];
}

/// 认选好的文件：太大、不是文字（图片之类）抛 [ImportException]，其他交给 [detectImportText]。
/// [fileName] 用来分辨 Chrome 和 Edge（两家导出的 CSV 一模一样）
DetectedImport detectImportFile(
  List<int> bytes,
  ImportContext context, {
  String? fileName,
}) {
  if (bytes.length > maxImportFileBytes) {
    throw const ImportException(ImportProblem.tooLarge);
  }
  final String text;
  try {
    text = utf8.decode(bytes);
  } on FormatException {
    throw const ImportException(ImportProblem.notRecognized);
  }
  return detectImportText(text, context, fileName: fileName);
}

/// 认一段文字（选的文件、粘贴的）：
///
/// - `{` 或 `[` 开头的 JSON：Mosaic 加密备份、栖钥加密备份、栖钥明文账号；别的 JSON 不认识
/// - 第一行是 `url`、`username`、`password` 的表头：浏览器的密码 CSV（`domain/browser_csv.dart`）
/// - 其他：一行一个的验证链接、CSV、原始密钥（栖钥的规则），哪一行不对报第几行
DetectedImport detectImportText(
  String text,
  ImportContext context, {
  String? fileName,
}) {
  // trim 也会去掉记事本存 UTF-8 时加在开头的 BOM
  final source = text.trim();
  if (source.isEmpty) throw const ImportException(ImportProblem.empty);
  if (source.length > maxImportFileBytes) {
    throw const ImportException(ImportProblem.tooLarge);
  }
  if (source.startsWith('{') || source.startsWith('[')) {
    final Object? json;
    try {
      json = jsonDecode(source);
    } on FormatException {
      throw const ImportException(ImportProblem.notRecognized);
    }
    if (MosaicBackup.recognize(json) case final sealed?) {
      return SealedImport(ImportSource.mosaicBackup, sealed);
    }
    if (QuietKey.recognize(json) case final sealed?) {
      return SealedImport(ImportSource.quietKey, sealed);
    }
    if (QuietKey.readPlainJson(json) case final accounts?) {
      return PlainImport(ImportSource.quietKey, context.entriesOf(accounts));
    }
    throw const ImportException(ImportProblem.notRecognized);
  }
  // 用没去掉前后空白的：行号要和文件里的一样（每行自己会去掉空白）
  if (BrowserCsv.read(text) case (final flavor, final logins)) {
    final name = fileName?.toLowerCase() ?? '';
    final source = flavor == BrowserCsvFlavor.firefox
        ? ImportSource.firefox
        : name.contains('edge')
        ? ImportSource.edge
        : name.contains('chrome')
        ? ImportSource.chrome
        : ImportSource.browser;
    return PlainImport(source, context.loginsOf(logins));
  }
  final accounts = QuietKey.readLines(text, newName: context.newName);
  return PlainImport(ImportSource.quietKey, context.entriesOf(accounts));
}

/// 用密码解开加密的。密码不对抛 [ImportProblem.wrongPassword]
Future<List<VaultEntry>> openSealedImport(
  SealedImport detected,
  String password,
  ImportContext context,
) async => switch (detected.source) {
  ImportSource.mosaicBackup => await MosaicBackup.open(
    detected.sealed,
    password,
  ),
  ImportSource.quietKey => context.entriesOf(
    await QuietKey.open(detected.sealed, password),
  ),
  // 浏览器的 CSV 没有加密的
  ImportSource.chrome ||
  ImportSource.edge ||
  ImportSource.firefox ||
  ImportSource.browser => throw StateError('浏览器的 CSV 不会是加密的'),
};
