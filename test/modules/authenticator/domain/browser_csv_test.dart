import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/modules/authenticator/domain/browser_csv.dart';
import 'package:mosaic/modules/authenticator/domain/import_formats.dart';
import 'package:mosaic/modules/authenticator/domain/vault_import.dart';

/// 浏览器导出的密码 CSV（P6-6c）。样子照 Chromium 的 `password_csv_writer.cc`、`csv_writer.cc`
/// 和 Firefox 的 `LoginExport.sys.mjs`
void main() {
  List<BrowserLogin> logins(String text) => BrowserCsv.read(text)!.$2;

  List<(String, String, String, String, String)> rows(String text) => [
    for (final l in logins(text))
      (l.title, l.url, l.username, l.password, l.notes),
  ];

  Matcher badLine(int line, ImportLineProblem problem) => isA<ImportException>()
      .having((e) => e.problem, 'problem', ImportProblem.badLine)
      .having((e) => e.position, 'position', line)
      .having((e) => e.lineProblem, 'lineProblem', problem);

  test('Chrome / Edge：只在需要时加引号；备注里有换行、逗号、引号；安卓 App；Windows 换行', () {
    const csv =
        'name,url,username,password,note\r\n'
        'github.com,https://github.com/login,me@example.com,p@ss,\r\n'
        'bank.com,https://www.bank.com/,me,"a,b""c",'
        '"第一行\r\n第二行, 还有 ""引号"""\r\n'
        '微信,android://abc@com.tencent.mm/,13800000000,wx,\r\n';
    final read = BrowserCsv.read(csv)!;
    expect(read.$1, BrowserCsvFlavor.chromium);
    expect(rows(csv), [
      ('github.com', 'https://github.com/login', 'me@example.com', 'p@ss', ''),
      ('bank.com', 'https://www.bank.com/', 'me', 'a,b"c', '第一行\n第二行, 还有 "引号"'),
      ('微信', 'android://abc@com.tencent.mm/', '13800000000', 'wx', ''),
    ]);
  });

  test('老版本的 Chrome（没有 note 一列）、列的顺序不同、表头大小写', () {
    expect(rows('Name,URL,Username,Password\nA,https://a.com,u,p\n'), [
      ('A', 'https://a.com', 'u', 'p', ''),
    ]);
    expect(rows('password,username,url\np,u,https://a.com'), [
      ('a.com', 'https://a.com', 'u', 'p', ''),
    ]);
  });

  test('Firefox：每格都带引号，空的不带；没有名称时用网址的域名（去掉 www.）', () {
    const csv =
        '"url","username","password","httpRealm","formActionOrigin","guid",'
        '"timeCreated","timeLastUsed","timePasswordChanged"\r\n'
        '"https://www.github.com","me","p1",,"https://github.com",'
        '"{5ec0d12f-e194-4279-ae1b-d7d281bb46f0}","1675178753239",'
        '"1684763722184","1675178753239"\r\n'
        '"https://intranet.example","","p2","Intranet",,"{x}","1","2","3"';
    final read = BrowserCsv.read(csv)!;
    expect(read.$1, BrowserCsvFlavor.firefox);
    expect(rows(csv), [
      ('github.com', 'https://www.github.com', 'me', 'p1', ''),
      ('intranet.example', 'https://intranet.example', '', 'p2', ''),
    ]);
  });

  test('密码原样（前后的空格也留着）；其他去掉前后空白；网址、用户名、密码都空的行不要', () {
    expect(
      rows(
        'name,url,username,password,note\n'
        ' A , https://a.com , u ,"  p  "," n "\n'
        ',,,,\n'
        '\n'
        'only note,,,,备注\n',
      ),
      [('A', 'https://a.com', 'u', '  p  ', 'n')],
    );
  });

  test('开头有 BOM（Excel、记事本存的）也认，表头带引号时也是', () {
    expect(rows('\uFEFFname,url,username,password\nA,https://a.com,u,p'), [
      ('A', 'https://a.com', 'u', 'p', ''),
    ]);
    expect(rows('\uFEFF"url","username","password"\n"https://a.com","u","p"'), [
      ('a.com', 'https://a.com', 'u', 'p', ''),
    ]);
  });

  test('不是浏览器的表头：返回 null（交给栖钥的规则）', () {
    expect(
      BrowserCsv.read('issuer,account,secret\nA,me,JBSWY3DPEHPK3PXP'),
      isNull,
    );
    expect(BrowserCsv.read('GitHub,me,JBSWY3DPEHPK3PXP'), isNull);
    expect(BrowserCsv.read('otpauth://totp/A?secret=JBSWY3DPEHPK3PXP'), isNull);
    expect(BrowserCsv.read('url,username\nhttps://a.com,u'), isNull);
    expect(BrowserCsv.read('"url,username,password'), isNull);
    expect(BrowserCsv.read(''), isNull);
  });

  test('引号没配对：报这一条开始的那一行（文件里真正的行号）', () {
    expect(
      () => BrowserCsv.read(
        'name,url,username,password,note\n'
        '\n'
        'A,https://a.com,u,p,"多行\n备注"\n'
        'B,https://b.com,u,p,"没有配对\n'
        'C,https://c.com,u,p,\n',
      ),
      // 第 3、4 行是 A（备注两行），B 从第 5 行开始
      throwsA(badLine(5, ImportLineProblem.csvQuote)),
    );
  });

  test('只有表头：是空的；太多：一次最多 5000 个', () {
    expect(
      () => BrowserCsv.read('name,url,username,password,note\r\n'),
      throwsA(
        isA<ImportException>().having(
          (e) => e.problem,
          'problem',
          ImportProblem.empty,
        ),
      ),
    );
    final many = StringBuffer('url,username,password\n');
    for (var i = 0; i <= maxImportEntries; i++) {
      many.writeln('https://a$i.com,u,p');
    }
    expect(
      () => BrowserCsv.read(many.toString()),
      throwsA(
        isA<ImportException>().having(
          (e) => e.problem,
          'problem',
          ImportProblem.tooMany,
        ),
      ),
    );
  });

  group('认格式（detectImportText）', () {
    var n = 0;
    final context = ImportContext(
      newId: () => 'id${n++}',
      now: DateTime.utc(2026, 12, 7),
      newName: (i) => '新账号 $i',
    );
    const chromium = 'name,url,username,password,note\nA,https://a.com,u,p,n\n';
    const firefox =
        '"url","username","password","httpRealm","formActionOrigin","guid",'
        '"timeCreated","timeLastUsed","timePasswordChanged"\n'
        '"https://a.com","u","p",,"https://a.com","{g}","1","2","3"\n';

    ImportSource sourceOf(String text, [String? fileName]) =>
        detectImportText(text, context, fileName: fileName).source;

    test('Chrome 和 Edge 的表头一样：按文件名分；看不出来的叫「浏览器」', () {
      expect(sourceOf(chromium, 'Chrome 密码.csv'), ImportSource.chrome);
      expect(sourceOf(chromium, 'Chrome Passwords.csv'), ImportSource.chrome);
      expect(
        sourceOf(chromium, 'Microsoft Edge Passwords.csv'),
        ImportSource.edge,
      );
      expect(sourceOf(chromium, 'EDGE 密码.csv'), ImportSource.edge);
      expect(sourceOf(chromium, 'passwords.csv'), ImportSource.browser);
      expect(sourceOf(chromium), ImportSource.browser);
      expect(sourceOf(firefox, 'logins.csv'), ImportSource.firefox);
      expect(sourceOf(firefox, 'chrome.csv'), ImportSource.firefox);
    });

    test('变成条目：新 id、导入的时间，网址放进 urls；栖钥的 CSV 照旧', () {
      final detected = detectImportText(
        chromium,
        context,
        fileName: 'Chrome.csv',
      ) as PlainImport;
      final e = detected.entries.single;
      expect(e.id, startsWith('id'));
      expect(e.createdAt, DateTime.utc(2026, 12, 7));
      expect(e.urls, ['https://a.com']);
      expect(
        (e.title, e.username, e.password, e.notes, e.otp),
        ('A', 'u', 'p', 'n', null),
      );
      expect(
        sourceOf('issuer,account,secret\nA,me,JBSWY3DPEHPK3PXP'),
        ImportSource.quietKey,
      );
      expect(sourceOf('A,me,JBSWY3DPEHPK3PXP'), ImportSource.quietKey);
      expect(ImportSource.firefox.isBrowser, isTrue);
      expect(ImportSource.quietKey.isBrowser, isFalse);
    });
  });
}
