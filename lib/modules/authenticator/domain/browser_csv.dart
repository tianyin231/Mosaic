import 'package:mosaic/modules/authenticator/domain/entry_list.dart';
import 'package:mosaic/modules/authenticator/domain/vault_entry.dart';
import 'package:mosaic/modules/authenticator/domain/vault_import.dart';

/// 哪一种浏览器的表头
enum BrowserCsvFlavor {
  /// Chrome、Edge（同一套代码导出的）：`name,url,username,password,note`
  chromium,

  /// Firefox：`"url","username","password","httpRealm","formActionOrigin","guid",…`
  firefox,
}

/// 浏览器 CSV 里的一个登录（还没变成条目，没有 id）
class BrowserLogin {
  const BrowserLogin({
    this.title = '',
    this.url = '',
    this.username = '',
    this.password = '',
    this.notes = '',
  });

  final String title;
  final String url;
  final String username;
  final String password;
  final String notes;

  VaultEntry toEntry(String id, DateTime now) => VaultEntry(
    id: id,
    createdAt: now,
    updatedAt: now,
    title: title,
    username: username,
    password: password,
    urls: url.isEmpty ? const [] : [url],
    notes: notes,
  );

  // 不带内容：可能进日志
  @override
  String toString() => 'BrowserLogin';
}

/// 浏览器导出的密码 CSV（P6-6c，模块说明 5.4b 节）。照两家导出的代码：
///
/// - Chromium（Chrome、Edge）`password_csv_writer.cc`：表头 `name,url,username,password,note`
///   （老版本没有 `note`），只在需要时加引号，Windows 上换行是 `\r\n`。网站的 `url` 是完整网址，
///   安卓 App 是 `android://…@包名/`
/// - Firefox `LoginExport.sys.mjs`：每格都带引号，没有名称一列（用网址的域名当名称）
///
/// 按表头认（列名不分大小写、顺序随意）：有 `url`、`username`、`password` 三列就是。名称一列
/// 叫 `name` 或 `title`，备注叫 `note` 或 `notes`；别的列不要。备注里可以有换行（在引号里）。
abstract final class BrowserCsv {
  /// [text] 是不是浏览器的密码 CSV：是就读出来（[ImportException]：哪一行不对、太多、是空的），
  /// 不是（第一行不是这样的表头）返回 null
  static (BrowserCsvFlavor, List<BrowserLogin>)? read(String text) {
    // 记事本、Excel 存的可能有 BOM
    final source = text.startsWith('\uFEFF') ? text.substring(1) : text;
    final first = source
        .split(RegExp(r'\r\n|\r|\n'))
        .firstWhere((l) => l.trim().isNotEmpty, orElse: () => '');
    final List<String> header;
    try {
      final records = _records(first);
      if (records.isEmpty) return null;
      header = [for (final f in records.first.$2) f.trim().toLowerCase()];
    } on _QuoteError {
      return null;
    }
    int? column(List<String> names) {
      for (final n in names) {
        final i = header.indexOf(n);
        if (i >= 0) return i;
      }
      return null;
    }

    final url = column(const ['url']);
    final username = column(const ['username']);
    final password = column(const ['password']);
    if (url == null || username == null || password == null) return null;
    final title = column(const ['name', 'title']);
    final notes = column(const ['note', 'notes']);
    final flavor =
        header.contains('httprealm') || header.contains('formactionorigin')
        ? BrowserCsvFlavor.firefox
        : BrowserCsvFlavor.chromium;

    final List<(int, List<String>)> rows;
    try {
      rows = _records(source).skip(1).toList();
    } on _QuoteError catch (e) {
      throw ImportException(
        ImportProblem.badLine,
        position: e.line,
        lineProblem: ImportLineProblem.csvQuote,
      );
    }
    if (rows.length > maxImportEntries) {
      throw const ImportException(ImportProblem.tooMany);
    }
    final logins = <BrowserLogin>[];
    for (final (_, fields) in rows) {
      String at(int? i) => i == null || i >= fields.length ? '' : fields[i];
      final login = BrowserLogin(
        url: at(url).trim(),
        username: at(username).trim(),
        // 密码原样：前后的空格也可能是密码的一部分
        password: at(password),
        title: at(title).trim(),
        notes: at(notes).trim(),
      );
      if (login.url.isEmpty &&
          login.username.isEmpty &&
          login.password.isEmpty) {
        continue;
      }
      logins.add(
        login.title.isNotEmpty
            ? login
            : BrowserLogin(
                // 没有名称（Firefox）：用网址的域名，不然列表里一排都是同一个邮箱
                title: urlHost(login.url) ?? '',
                url: login.url,
                username: login.username,
                password: login.password,
                notes: login.notes,
              ),
      );
    }
    if (logins.isEmpty) throw const ImportException(ImportProblem.empty);
    return (flavor, logins);
  }

  /// 拆成一条条记录：（从文件的第几行开始，每格）。逗号分隔；双引号里的逗号、换行不算，`""` 是一个引号；
  /// 换行可以是 `\r\n`、`\n`、`\r`（引号里的换行统一成 `\n`）。空行不算一条。引号没配对抛 [_QuoteError]
  static List<(int, List<String>)> _records(String text) {
    final records = <(int, List<String>)>[];
    var fields = <String>[];
    final field = StringBuffer();
    var line = 1;
    var start = 1;
    var quoted = false;

    void endRecord() {
      fields.add(field.toString());
      field.clear();
      if (fields.length > 1 || fields.first.trim().isNotEmpty) {
        records.add((start, fields));
      }
      fields = <String>[];
    }

    for (var i = 0; i < text.length; i++) {
      final c = text[i];
      final crlf = c == '\r' && i + 1 < text.length && text[i + 1] == '\n';
      if (quoted) {
        if (c == '"') {
          if (i + 1 < text.length && text[i + 1] == '"') {
            field.write('"');
            i++;
          } else {
            quoted = false;
          }
        } else if (c == '\r' || c == '\n') {
          field.write('\n');
          line++;
          if (crlf) i++;
        } else {
          field.write(c);
        }
      } else if (c == '"' && field.isEmpty) {
        quoted = true;
      } else if (c == ',') {
        fields.add(field.toString());
        field.clear();
      } else if (c == '\r' || c == '\n') {
        endRecord();
        if (crlf) i++;
        line++;
        start = line;
      } else {
        field.write(c);
      }
    }
    if (quoted) throw _QuoteError(start);
    endRecord();
    return records;
  }
}

class _QuoteError implements Exception {
  const _QuoteError(this.line);

  final int line;
}
