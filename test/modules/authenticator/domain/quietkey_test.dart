import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/core/services/secure/password_seal.dart';
import 'package:mosaic/modules/authenticator/domain/import_formats.dart';
import 'package:mosaic/modules/authenticator/domain/otp_problem.dart';
import 'package:mosaic/modules/authenticator/domain/quietkey.dart';
import 'package:mosaic/modules/authenticator/domain/totp.dart';
import 'package:mosaic/modules/authenticator/domain/vault_entry.dart';
import 'package:mosaic/modules/authenticator/domain/vault_import.dart';

/// 栖钥的五种格式（模块说明 5.4 节）。`test/fixtures/authenticator/quietkey/` 里的文件是用栖钥
/// 自己的 core.mjs（提交 2fbd2bc）生成的，`expected.json` 是栖钥读它们的结果
/// （生成方法见 `tools/dev/quietkey/make_fixtures.mjs`）。
///
/// 我们导出的栖钥加密备份、验证链接，2026-12-05 一次性用栖钥的 `decryptVault`、`parseInput` 验证过能读
/// （60 万次的真实备份；结果见 PROGRESS 会话日志「P6-6b」）
/// 文字格式都不带分组
const _noGroups = ['', '', '', ''];

void main() {
  const dir = 'test/fixtures/authenticator/quietkey';
  final expected = jsonDecode(
    File('$dir/expected.json').readAsStringSync(),
  ) as Map<String, Object?>;
  final password = expected['password']! as String;

  var nextId = 0;
  final context = ImportContext(
    newId: () => 'id-${nextId++}',
    now: DateTime.utc(2026, 12, 5),
    newName: (n) => n == null ? '新账号' : '新账号 $n',
  );

  String file(String name) => File('$dir/$name').readAsStringSync();

  /// 和栖钥读出来的比：名称、账号、验证码设置、常用、分组。没写分组时栖钥填「个人」，我们留空
  /// （导入时写成「栖钥」），这时用 [groups] 写出我们该读出的分组
  void matchesQuietKey(
    List<VaultEntry> entries,
    String name, {
    List<String>? groups,
  }) {
    final want = (expected[name]! as List).cast<Map<String, Object?>>();
    expect(entries, hasLength(want.length), reason: name);
    for (var i = 0; i < want.length; i++) {
      final e = entries[i];
      final w = want[i];
      expect(e.title, w['issuer'], reason: '$name #$i issuer');
      expect(e.username, w['account'], reason: '$name #$i account');
      expect(e.otp!.secret, w['secret'], reason: '$name #$i secret');
      expect(e.otp!.algorithm.label, w['algorithm'], reason: '$name #$i');
      expect(e.otp!.digits, w['digits'], reason: '$name #$i digits');
      expect(e.otp!.period, w['period'], reason: '$name #$i period');
      expect(e.favorite, w['favorite'], reason: '$name #$i favorite');
      expect(e.group, groups?[i] ?? w['group'], reason: '$name #$i group');
    }
  }

  List<VaultEntry> plainEntries(String text) {
    final detected = detectImportText(text, context);
    expect(detected, isA<PlainImport>());
    expect(detected.source, ImportSource.quietKey);
    return (detected as PlainImport).entries;
  }

  ImportException problemOf(String text) {
    try {
      detectImportText(text, context);
    } on ImportException catch (e) {
      return e;
    }
    fail('应该导入不了');
  }

  group('读栖钥生成的文件', () {
    test('明文账号 JSON', () {
      matchesQuietKey(plainEntries(file('plain.json')), 'plain.json');
    });

    test('验证链接（名称里有冒号、账号里有 +）', () {
      matchesQuietKey(
        plainEntries(file('uris.txt')),
        'uris.txt',
        groups: _noGroups,
      );
    });

    test('原始密钥：名字是「新账号 n」', () {
      matchesQuietKey(
        plainEntries(file('secrets.txt')),
        'secrets.txt',
        groups: _noGroups,
      );
    });

    test('CSV：带表头的（引号、算法写成 sha-256）、不带表头的（密钥里有空格）', () {
      matchesQuietKey(
        plainEntries(file('header.csv')),
        'header.csv',
        groups: ['工作', ''],
      );
      matchesQuietKey(
        plainEntries(file('plain.csv')),
        'plain.csv',
        groups: _noGroups,
      );
    });

    test('加密备份（60 万次，要算几秒）', () async {
      final detected = detectImportText(file('encrypted.json'), context);
      expect(detected, isA<SealedImport>());
      expect(detected.source, ImportSource.quietKey);
      final entries = await openSealedImport(
        detected as SealedImport,
        password,
        context,
      );
      matchesQuietKey(entries, 'encrypted.json');
    }, timeout: const Timeout(Duration(minutes: 2)));
  });

  test('只有一个原始密钥：名字是「新账号」；新条目有 id 和时间', () {
    final entries = plainEntries('JBSWY3DPEHPK3PXP');
    expect(entries.single.title, '新账号');
    expect(entries.single.id, startsWith('id-'));
    expect(entries.single.createdAt, DateTime.utc(2026, 12, 5));
  });

  test('记事本存的 BOM、Windows 换行都认', () {
    final entries = plainEntries(
      '\uFEFFGitHub,me,JBSWY3DPEHPK3PXP\r\nGitLab,me,GEZDGNBVGY3TQOJQ\r\n',
    );
    expect(entries.map((e) => e.title), ['GitHub', 'GitLab']);
  });

  group('哪一行不对：报真正的行号和原因，整份都不导入', () {
    test('CSV 列数不对（开头、中间的空行也算行号）', () {
      final e = problemOf('\n GitHub,me,JBSWY3DPEHPK3PXP\n\nbad,line');
      expect(e.problem, ImportProblem.badLine);
      expect(e.position, 4);
      expect(e.lineProblem, ImportLineProblem.csvColumns);
    });

    test('密钥抄错了', () {
      final e = problemOf(
        'otpauth://totp/A?secret=JBSWY3DPEHPK3PXP\nNOT-BASE32!',
      );
      expect(e.position, 2);
      expect(e.otpProblem, OtpProblem.secretInvalidChars);
    });

    test('HOTP、迁移二维码的链接', () {
      expect(
        problemOf('otpauth://hotp/A?secret=JBSWY3DPEHPK3PXP').otpProblem,
        OtpProblem.notTotpLink,
      );
      expect(
        problemOf('otpauth-migration://offline?data=abc').otpProblem,
        OtpProblem.notTotpLink,
      );
    });

    test('CSV 引号没配对；表头里的也算', () {
      expect(
        problemOf('"GitHub,me,JBSWY3DPEHPK3PXP').lineProblem,
        ImportLineProblem.csvQuote,
      );
      final header = problemOf('"issuer,secret\nA,JBSWY3DPEHPK3PXP');
      expect(header.position, 1);
      expect(header.lineProblem, ImportLineProblem.csvQuote);
    });

    test('带表头的 CSV：位数、周期不支持', () {
      final e = problemOf(
        'issuer,secret,digits,period\n'
        'A,JBSWY3DPEHPK3PXP,7,30',
      );
      expect(e.position, 2);
      expect(e.otpProblem, OtpProblem.unsupportedDigits);
      expect(
        problemOf('issuer,secret,digits,period\nA,JBSWY3DPEHPK3PXP,6,10')
            .otpProblem,
        OtpProblem.unsupportedPeriod,
      );
      // 空着的当成没写（栖钥会报错，这里宽松一点）
      expect(
        plainEntries('issuer,secret,digits,period\nA,JBSWY3DPEHPK3PXP,,')
            .single
            .otp,
        OtpParams(secret: 'JBSWY3DPEHPK3PXP'),
      );
    });

    test('JSON：第几个账号不对（HOTP、不是对象、算法不支持）', () {
      final hotp = problemOf(
        jsonEncode([
          {'secret': 'JBSWY3DPEHPK3PXP'},
          {'secret': 'JBSWY3DPEHPK3PXP', 'type': 'hotp'},
        ]),
      );
      expect(hotp.problem, ImportProblem.badAccount);
      expect(hotp.position, 2);
      expect(hotp.lineProblem, ImportLineProblem.notTotp);
      expect(
        problemOf(
          jsonEncode({
            'accounts': ['text'],
          }),
        ).lineProblem,
        ImportLineProblem.notAccount,
      );
      expect(
        problemOf(
          jsonEncode([
            {'secret': 'JBSWY3DPEHPK3PXP', 'algorithm': 'MD5'},
          ]),
        ).otpProblem,
        OtpProblem.unsupportedAlgorithm,
      );
    });

    test('空的、太多、不认识的 JSON、不是文字', () {
      expect(problemOf('  \n ').problem, ImportProblem.empty);
      expect(
        problemOf(List.filled(5001, 'JBSWY3DPEHPK3PXP').join('\n')).problem,
        ImportProblem.tooMany,
      );
      expect(
        problemOf(jsonEncode({'hello': 1})).problem,
        ImportProblem.notRecognized,
      );
      expect(
        problemOf(jsonEncode({'format': 'quietkey', 'version': 2})).problem,
        ImportProblem.unknownVersion,
      );
      expect(
        () => detectImportFile([0xff, 0xfe, 0x00, 0x89], context),
        throwsA(
          isA<ImportException>().having(
            (e) => e.problem,
            'problem',
            ImportProblem.notRecognized,
          ),
        ),
      );
    });
  });

  group('导出给栖钥', () {
    VaultEntry entryOf(Map<String, Object?> a, int i) => VaultEntry(
      id: 'e$i',
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
      title: a['issuer']! as String,
      username: a['account']! as String,
      group: a['group']! as String,
      favorite: a['favorite']! as bool,
      otp: OtpParams(
        secret: a['secret']! as String,
        algorithm: OtpAlgorithm.parse(a['algorithm']! as String)!,
        digits: a['digits']! as int,
        period: a['period']! as int,
      ),
    );

    final accounts = (expected['plain.json']! as List)
        .cast<Map<String, Object?>>();
    final entries = [
      for (var i = 0; i < accounts.length; i++) entryOf(accounts[i], i),
      // 没有验证码的不导出
      VaultEntry(
        id: 'no-otp',
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
        title: '只有密码',
        password: 'secret',
      ),
    ];

    test('验证链接：和栖钥导出的一个字都不差', () {
      expect(QuietKey.exportUris(entries), file('uris.txt'));
      expect(QuietKey.exportUris([entries.last]), '');
    });

    test('加密备份：栖钥的格式，只带有验证码的，密码不带', () async {
      final bytes = await QuietKey.exportEncrypted(
        entries,
        password,
        iterations: 1000,
      );
      final json = jsonDecode(utf8.decode(bytes)) as Map<String, Object?>;
      expect(json['format'], 'quietkey');
      expect(json['version'], 1);
      expect(json['kdf'], 'PBKDF2-SHA256');

      final sealed = QuietKey.recognize(json)!;
      final rows = jsonDecode(
        utf8.decode(await openWithPassword(sealed, password)),
      ) as List;
      expect(rows, accounts); // 和栖钥自己导出的明文账号一模一样（不带 id）
      expect(utf8.decode(bytes), isNot(contains('只有密码')));

      final back = await QuietKey.open(sealed, password);
      expect(back.map((a) => a.title), [for (final a in accounts) a['issuer']]);
      expect(
        () => QuietKey.open(sealed, 'wrong'),
        throwsA(
          isA<ImportException>().having(
            (e) => e.problem,
            'problem',
            ImportProblem.wrongPassword,
          ),
        ),
      );
    });

    test('默认 60 万次（栖钥只认这个）', () {
      expect(QuietKey.iterations, defaultPbkdf2Iterations);
    });
  });
}
