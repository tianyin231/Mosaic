import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/core/services/secure/password_seal.dart';
import 'package:mosaic/modules/authenticator/domain/import_formats.dart';
import 'package:mosaic/modules/authenticator/domain/mosaic_backup.dart';
import 'package:mosaic/modules/authenticator/domain/totp.dart';
import 'package:mosaic/modules/authenticator/domain/vault_data.dart';
import 'package:mosaic/modules/authenticator/domain/vault_entry.dart';
import 'package:mosaic/modules/authenticator/domain/vault_import.dart';

final _context = ImportContext(
  newId: () => 'new-id',
  now: DateTime.utc(2026, 12, 5),
  newName: (n) => n == null ? '新账号' : '新账号 $n',
);

PasswordSealed _sealed(List<int> bytes) =>
    MosaicBackup.recognize(jsonDecode(utf8.decode(bytes)))!;

/// Mosaic 加密备份（模块说明 5.3）：导出、认格式、解开；各种导入不了的情况
void main() {
  // PBKDF2 用少一点的次数，测试快
  const iterations = 1000;
  const password = 'correct horse 电池';
  final t0 = DateTime.utc(2026, 12, 1, 9);

  VaultEntry entry(String id, {String title = '', DateTime? deletedAt}) =>
      VaultEntry(
        id: id,
        createdAt: t0,
        updatedAt: t0,
        title: title,
        password: 'pw-$id',
        otp: OtpParams(secret: 'JBSWY3DPEHPK3PXP'),
        deletedAt: deletedAt,
      );

  final data = VaultData(
    entries: [
      entry('a', title: 'GitHub'),
      entry('b', title: '支付宝'),
      entry('gone', title: '删掉的', deletedAt: t0),
    ],
  );

  Future<ImportProblem> problemOf(Future<Object?> Function() f) async {
    try {
      await f();
    } on ImportException catch (e) {
      return e.problem;
    }
    fail('应该导入不了');
  }

  test('导出再导入：内容一样，「最近删除」里的不带；文件的样子', () async {
    final bytes = await MosaicBackup.export(
      data,
      password,
      iterations: iterations,
    );
    final json = jsonDecode(utf8.decode(bytes)) as Map<String, Object?>;
    expect(json['format'], 'mosaic-passwords');
    expect(json['version'], 1);
    expect(json['kdf'], 'PBKDF2-SHA256');
    expect(json['iterations'], iterations);
    // 文件里看不到密码
    expect(utf8.decode(bytes), isNot(contains('pw-a')));

    // 解开的原文里就没有「最近删除」的（不是导入时才筛掉）
    final plain = jsonDecode(
      utf8.decode(await openWithPassword(_sealed(bytes), password)),
    ) as Map<String, Object?>;
    expect(plain['schema'], currentVaultSchema);
    expect(
      [for (final e in plain['entries']! as List) (e as Map)['id']],
      ['a', 'b'],
    );

    final entries = await MosaicBackup.open(_sealed(bytes), password);
    expect(entries.map((e) => e.toJson()), [
      data.byId('a')!.toJson(),
      data.byId('b')!.toJson(),
    ]);
  });

  test('密码不对、文件被改过：wrongPassword', () async {
    final bytes = await MosaicBackup.export(
      data,
      password,
      iterations: iterations,
    );
    final sealed = _sealed(bytes);
    expect(
      await problemOf(() => MosaicBackup.open(sealed, 'wrong password')),
      ImportProblem.wrongPassword,
    );

    final json = jsonDecode(utf8.decode(bytes)) as Map<String, Object?>;
    final cipher = base64.decode(json['data']! as String);
    cipher[0] ^= 1;
    json['data'] = base64.encode(cipher);
    final tampered = _sealed(utf8.encode(jsonEncode(json)));
    expect(
      await problemOf(() => MosaicBackup.open(tampered, password)),
      ImportProblem.wrongPassword,
    );
  });

  test('认格式：Mosaic 备份认得出；别的 JSON、版本不对、字段坏了、太大', () async {
    ImportProblem fromFile(Object content) {
      final bytes = content is String
          ? utf8.encode(content)
          : utf8.encode(jsonEncode(content));
      try {
        detectImportFile(bytes, _context);
      } on ImportException catch (e) {
        return e.problem;
      }
      fail('应该认不出');
    }

    final goodBytes = await MosaicBackup.export(
      data,
      password,
      iterations: iterations,
    );
    final detected = detectImportFile(goodBytes, _context);
    expect(detected, isA<SealedImport>());
    expect(detected.source, ImportSource.mosaicBackup);
    final good = jsonDecode(utf8.decode(goodBytes)) as Map<String, Object?>;

    expect(fromFile('{not json'), ImportProblem.notRecognized);
    expect(
      fromFile({...good, 'format': 'something-else'}),
      ImportProblem.notRecognized,
    );
    expect(fromFile({...good, 'version': 2}), ImportProblem.unknownVersion);
    expect(fromFile({...good}..remove('salt')), ImportProblem.damaged);
    expect(fromFile({...good, 'iv': 'not base64!'}), ImportProblem.damaged);
    expect(
      fromFile(String.fromCharCodes(List.filled(maxImportFileBytes + 1, 32))),
      ImportProblem.tooLarge,
    );
  });

  test('解开后：更新版本的 schema → tooNew；内容不是条目 → damaged', () async {
    Future<PasswordSealed> sealedPlain(Object plain) => sealWithPassword(
      format: MosaicBackup.format,
      version: MosaicBackup.version,
      password: password,
      plaintext: utf8.encode(jsonEncode(plain)),
      iterations: iterations,
    );

    expect(
      await problemOf(
        () async => MosaicBackup.open(
          await sealedPlain({'schema': 99, 'entries': <Object>[]}),
          password,
        ),
      ),
      ImportProblem.tooNew,
    );
    expect(
      await problemOf(
        () async => MosaicBackup.open(
          await sealedPlain({
            'schema': 1,
            'entries': [
              {'id': 1},
            ],
          }),
          password,
        ),
      ),
      ImportProblem.damaged,
    );
    expect(
      await problemOf(
        () async => MosaicBackup.open(await sealedPlain('text'), password),
      ),
      ImportProblem.damaged,
    );
  });

  test('文件名带本地日期', () {
    expect(
      MosaicBackup.fileName(DateTime(2026, 3, 7, 23, 59)),
      'Mosaic 密码备份 2026-03-07.json',
    );
  });
}
