import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';
import 'package:mosaic/core/services/secure/encrypted_file.dart';
import 'package:mosaic/core/services/secure/key_store.dart';
import 'package:mosaic/modules/authenticator/data/vault_store.dart';
import 'package:mosaic/modules/authenticator/domain/totp.dart';
import 'package:mosaic/modules/authenticator/domain/vault_data.dart';
import 'package:mosaic/modules/authenticator/domain/vault_entry.dart';

import '../../../helpers/memory_key_store.dart';

final _t0 = DateTime.utc(2026, 12, 4);

// 日志检查用：这些字不能出现在任何一条日志里
const _password = 'hunter2-密码';
const _secret = 'JBSWY3DPEHPK3PXP';

VaultData _sample({String title = 'GitHub'}) => const VaultData().upsert(
  VaultEntry(
    id: 'e1',
    createdAt: _t0,
    updatedAt: _t0,
    title: title,
    username: 'me@example.com',
    password: _password,
    otp: OtpParams(secret: _secret),
  ),
  _t0,
);

void main() {
  late Directory dir;
  late MemoryKeyStore keys;
  late List<LogRecord> logs;
  late StreamSubscription<LogRecord> logSub;

  VaultStore store() =>
      VaultStore(dir: dir, keys: keys, log: Logger('module.authenticator'));
  File file(String name) => File('${dir.path}/$name');
  Uint8List vaultKey() => keys.values[VaultStore.keyName]!;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('vault_store_test');
    keys = MemoryKeyStore();
    logs = [];
    Logger.root.level = Level.ALL;
    logSub = Logger.root.onRecord.listen(logs.add);
  });

  tearDown(() async {
    await logSub.cancel();
    // 每个测试的日志里都不能有密码、密钥
    for (final r in logs) {
      expect(r.message, isNot(contains(_password)));
      expect(r.message, isNot(contains(_secret)));
      expect('${r.error}', isNot(contains(_password)));
    }
    await dir.delete(recursive: true);
  });

  test('第一次用：是空的，什么都不建；第一次存时才建钥匙和文件，再打开读得回来', () async {
    final s = store();
    final first = await s.load();
    expect(first.problem, isNull);
    expect(first.data!.entries, isEmpty);
    expect(keys.values, isEmpty);
    expect(file('vault.bin').existsSync(), isFalse);

    await s.save(_sample());
    expect(vaultKey(), hasLength(32));
    expect(file('vault.bin').existsSync(), isTrue);
    expect(file('vault.bin').readAsStringSync(), isNot(contains(_password)));

    final again = await store().load();
    expect(again.problem, isNull);
    expect(again.recovered, isFalse);
    final entry = again.data!.byId('e1')!;
    expect(entry.password, _password);
    expect(entry.otp!.secret, _secret);
  });

  test('连着存几次：按顺序写，最后一次的留下；钥匙只建一次', () async {
    final s = store();
    await s.load();
    unawaited(s.save(_sample(title: '1')));
    unawaited(s.save(_sample(title: '2')));
    await s.save(_sample(title: '3'));
    expect(keys.writes, 1);
    final back = await store().load();
    expect(back.data!.byId('e1')!.title, '3');
  });

  test('有文件、系统里没有钥匙（重装了系统）：keyMissing，不能写，文件不动', () async {
    final s = store();
    await s.load();
    await s.save(_sample());
    keys.values.clear();
    final before = file('vault.bin').readAsStringSync();

    final s2 = store();
    final r = await s2.load();
    expect(r.problem, VaultProblem.keyMissing);
    expect(r.data, isNull);
    expect(() => s2.save(const VaultData()), throwsStateError);
    expect(file('vault.bin').readAsStringSync(), before);
    expect(keys.values, isEmpty); // 也没有偷偷建新钥匙
  });

  test('钥匙不对：unreadable；系统存储出错：keyStoreFailed（都不能写）', () async {
    final s = store();
    await s.load();
    await s.save(_sample());

    keys.values[VaultStore.keyName] = Uint8List(32);
    final wrong = store();
    expect((await wrong.load()).problem, VaultProblem.unreadable);
    expect(() => wrong.save(const VaultData()), throwsStateError);

    keys.failReads = true;
    final failing = store();
    expect((await failing.load()).problem, VaultProblem.keyStoreFailed);
    expect(() => failing.save(const VaultData()), throwsStateError);
  });

  test('解开了但内容不对：damaged；更新版本存的：tooNew', () async {
    final s = store();
    await s.load();
    await s.save(_sample());
    final ef = EncryptedFile(file('vault.bin'), format: VaultStore.fileFormat);

    await ef.write(vaultKey(), utf8.encode('不是 JSON $_password'));
    expect((await store().load()).problem, VaultProblem.damaged);

    await ef.write(vaultKey(), utf8.encode('{"schema":1,"entries":[{}]}'));
    expect((await store().load()).problem, VaultProblem.damaged);

    await ef.write(vaultKey(), utf8.encode('{"schema":99,"entries":[]}'));
    final tooNew = store();
    expect((await tooNew.load()).problem, VaultProblem.tooNew);
    expect(() => tooNew.save(const VaultData()), throwsStateError);
  });

  test('正本坏了：用上一版，告诉界面「恢复的」', () async {
    final s = store();
    await s.load();
    await s.save(_sample(title: '旧的'));
    await s.save(_sample(title: '新的'));
    file('vault.bin').writeAsStringSync('坏了');

    final r = await store().load();
    expect(r.problem, isNull);
    expect(r.recovered, isTrue);
    expect(r.data!.byId('e1')!.title, '旧的');
  });

  test('「重新开始」：旧文件改名留着，钥匙删掉，之后用新钥匙存', () async {
    final s = store();
    await s.load();
    await s.save(_sample());
    keys.values.clear();

    final s2 = store();
    expect((await s2.load()).problem, VaultProblem.keyMissing);
    await s2.setAsideUnreadable(DateTime.utc(2026, 12, 4, 10, 30, 5));
    expect(file('vault.bin.unreadable-20261204103005').existsSync(), isTrue);
    expect(file('vault.bin').existsSync(), isFalse);

    await s2.save(_sample(title: '重新开始'));
    final r = await store().load();
    expect(r.data!.byId('e1')!.title, '重新开始');
  });

  test('没有文件、系统里有读不出的旧钥匙（安卓从备份恢复的）：删掉重建', () async {
    final old = Uint8List(32);
    keys.values[VaultStore.keyName] = old;
    keys.brokenUntilDeleted = true;
    final s = store();
    expect((await s.load()).problem, isNull); // 没有文件：不读钥匙
    await s.save(_sample());
    expect(keys.deletes, 1);
    expect(vaultKey(), isNot(old));
    expect((await store().load()).data!.byId('e1'), isNotNull);
  });

  test('没有文件、系统里有能用的旧钥匙：接着用，不重建', () async {
    final old = Uint8List.fromList(List.generate(32, (i) => i));
    keys.values[VaultStore.keyName] = old;
    final s = store();
    await s.load();
    await s.save(_sample());
    expect(keys.writes, 0);
    expect(vaultKey(), old);
  });

  test('钥匙存不进系统：save 报错并记日志，下次还能再试', () async {
    final s = store();
    await s.load();
    keys.failWrites = true;
    await expectLater(s.save(_sample()), throwsA(isA<KeyStoreException>()));
    expect(
      logs.where((r) => r.level == Level.SEVERE && r.message.contains('没存上')),
      isNotEmpty,
    );
    expect(file('vault.bin').existsSync(), isFalse);

    keys.failWrites = false;
    await s.save(_sample());
    expect((await store().load()).data!.byId('e1'), isNotNull);
  });

  test('访问密码的校验值放在系统安全存储里（P6-9）：读、存、删', () async {
    final s = store();
    expect(await s.readAccessPassword(), isNull);
    await s.writeAccessPassword(Uint8List.fromList([1, 2, 3]));
    expect(keys.values[VaultStore.accessPasswordKeyName], [1, 2, 3]);
    expect(await s.readAccessPassword(), [1, 2, 3]);
    await s.deleteAccessPassword();
    expect(await s.readAccessPassword(), isNull);
  });

  test('忘了访问密码「清空重来」：文件、钥匙、访问密码都删掉，之后是空的、能存', () async {
    final s = store();
    await s.load();
    await s.save(_sample());
    await s.save(_sample(title: '第二版')); // 有上一版 .bak
    await s.writeAccessPassword(Uint8List.fromList([9]));
    final other = File('${dir.path}/别的文件.txt')..writeAsStringSync('留着');

    await s.wipe();
    for (final name in ['vault.bin', 'vault.bin.bak', 'vault.bin.tmp']) {
      expect(file(name).existsSync(), isFalse, reason: name);
    }
    expect(other.existsSync(), isTrue);
    expect(keys.values, isEmpty);

    final r = await store().load();
    expect(r.data!.entries, isEmpty);
    await s.save(_sample(title: '重来'));
    expect((await store().load()).data!.byId('e1')!.title, '重来');
  });

  test('清空时出错：访问密码最后删，还在（不会变成没清空又没锁）', () async {
    final s = store();
    await s.load();
    await s.save(_sample());
    await s.writeAccessPassword(Uint8List.fromList([9]));
    keys.failDeletesOf.add(VaultStore.keyName); // 删保险库的钥匙时出错
    await expectLater(s.wipe(), throwsA(isA<KeyStoreException>()));
    expect(keys.values[VaultStore.accessPasswordKeyName], [9]);
  });
}
