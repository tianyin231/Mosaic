import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';

import 'package:mosaic/core/module/module_providers.dart';
import 'package:mosaic/modules/authenticator/data/backup_files.dart';
import 'package:mosaic/modules/authenticator/data/vault_store_owner.dart';
import 'package:mosaic/modules/authenticator/domain/mosaic_backup.dart';
import 'package:mosaic/modules/authenticator/domain/quietkey.dart';
import 'package:mosaic/modules/authenticator/domain/totp.dart';
import 'package:mosaic/modules/authenticator/domain/vault_data.dart';
import 'package:mosaic/modules/authenticator/domain/vault_entry.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/backup_prefs.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/generator_prefs.dart';

import '../../../../helpers/io_harness.dart';
import '../vault_harness.dart';

const _backupPassword = 'backup-pass 备份';

/// 测试用的验证码密钥（不能进日志）
const _secretA = 'JBSWY3DPEHPK3PXP';
const _secretB = 'GEZDGNBVGY3TQOJQ';

/// 测试用的浏览器密码（不能进日志）
const _browserPassA = 'chrome-pass-A1';
const _browserPassB = 'chrome-pass-B2';

/// 导入导出页（P6-6a、6b）：导出 Mosaic 加密备份（备份密码输两遍）、导入（输密码 → 预览 → 导入）、
/// 导入不了的说明；列表顶上的备份提醒。栖钥：粘贴导入、加密备份导入、导出栖钥加密备份和验证链接。
/// 浏览器的密码 CSV（P6-6c）：可能重复、提醒删文件、分组
void main() {
  late VaultHarness h;
  late List<LogRecord> logs;
  late StreamSubscription<LogRecord> logSub;

  setUp(() {
    h = VaultHarness();
    logs = [];
    Logger.root.level = Level.ALL;
    logSub = Logger.root.onRecord.listen(logs.add);
  });

  tearDown(() async {
    await logSub.cancel();
    // 日志里不能有备份密码（模块说明第 9 节）
    for (final r in logs) {
      expect(r.message, isNot(contains(_backupPassword)));
      expect(r.message, isNot(contains('wrong password')));
      expect(r.message, isNot(contains(_secretA)));
      expect(r.message, isNot(contains(_secretB)));
      expect(r.message, isNot(contains(_browserPassA)));
      expect(r.message, isNot(contains(_browserPassB)));
    }
  });

  final seed = VaultData(
    entries: [
      testEntry('a', title: 'Alpha'),
      testEntry('g', title: 'GitHub'),
    ],
  );

  String today() {
    final d = vaultTestNow.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)}';
  }

  Future<void> openBackupPage(WidgetTester tester) =>
      tapTooltip(tester, '导入导出');

  Future<Uint8List> backupOf(
    WidgetTester tester,
    List<VaultEntry> entries,
  ) async {
    final bytes = await tester.runAsync(
      () => MosaicBackup.export(
        VaultData(entries: entries),
        _backupPassword,
        iterations: vaultTestIterations,
      ),
    );
    return Uint8List.fromList(bytes!);
  }

  int? setting(ProviderContainer c, String key) =>
      c.read(moduleContextProvider(authenticatorModuleId)).settings.getInt(key);

  testWidgets('导出：密码太短、两次不一样都拦住；导出后能用这个密码解开，记下备份时间', (tester) async {
    final c = await h.pumpApp(tester, seed: seed);
    await openBackupPage(tester);
    expect(find.text('还没备份过'), findsOneWidget);

    await tapFinder(tester, find.text('导出…').first);
    expect(find.text('2 条会用这个密码加密（「最近删除」里的不带）。'), findsOneWidget);
    await typeInto(tester, vaultField('备份密码'), 'short');
    await typeInto(tester, vaultField('再输一遍'), 'short');
    await tapText(tester, '导出');
    expect(find.text('备份密码至少要 8 位'), findsOneWidget);

    await typeInto(tester, vaultField('备份密码'), _backupPassword);
    await typeInto(tester, vaultField('再输一遍'), '$_backupPassword!');
    await tapText(tester, '导出');
    expect(find.text('两次输的不一样'), findsOneWidget);
    expect(h.files.saved, isEmpty);

    await typeInto(tester, vaultField('再输一遍'), _backupPassword);
    await tapText(tester, '导出');
    final name = MosaicBackup.fileName(vaultTestNow.toLocal());
    await waitFor(tester, find.text('已导出：$name'));

    final (savedName, bytes) = h.files.saved.single;
    expect(savedName, name);
    final entries = await tester.runAsync(
      () => MosaicBackup.open(
        MosaicBackup.recognize(jsonDecode(utf8.decode(bytes)))!,
        _backupPassword,
      ),
    );
    expect(entries!.map((e) => e.title), ['Alpha', 'GitHub']);

    expect(find.text('${today()}（今天）'), findsOneWidget);
    expect(
      setting(c, AuthenticatorSettingKeys.lastBackupAt),
      vaultTestNow.millisecondsSinceEpoch,
    );
    await letToastsGo(tester);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('另存为点了取消：不算备份过', (tester) async {
    h.files.cancelSave = true;
    final c = await h.pumpApp(tester, seed: seed);
    await openBackupPage(tester);
    await tapFinder(tester, find.text('导出…').first);
    await typeInto(tester, vaultField('备份密码'), _backupPassword);
    await typeInto(tester, vaultField('再输一遍'), _backupPassword);
    await tapText(tester, '导出');
    // 等加密做完（在后台 isolate 里）、弹窗关上
    for (var i = 0; i < 50 && find.text('再输一遍').evaluate().isNotEmpty; i++) {
      await settleIo(tester, rounds: 1);
    }
    expect(find.text('再输一遍'), findsNothing);
    expect(h.files.saved, isEmpty);
    expect(find.text('还没备份过'), findsOneWidget);
    expect(setting(c, AuthenticatorSettingKeys.lastBackupAt), isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('导入：密码不对留在弹窗里；预览新加、补验证码、跳过；导入后都在', (tester) async {
    final code = OtpParams(secret: 'JBSWY3DPEHPK3PXP');
    final bytes = await backupOf(tester, [
      testEntry('a', title: '备份里的 Alpha'), // 同一个 id：跳过
      testEntry('x', title: 'github').copyWith(otp: code), // 补进 GitHub
      testEntry('n', title: 'New'),
    ]);
    h.files.pickNext('Mosaic 密码备份 2026-12-01.json', bytes);
    final c = await h.pumpApp(tester, seed: seed);
    await openBackupPage(tester);

    await tapText(tester, '选择文件…');
    expect(find.text('输入备份密码'), findsOneWidget);
    expect(find.textContaining('Mosaic 密码备份 2026-12-01.json'), findsOneWidget);
    await typeInto(tester, vaultField('备份密码'), 'wrong password');
    await tapText(tester, '打开');
    await waitFor(tester, find.text('备份密码不对，或者文件被改过'));
    expect(find.text('输入备份密码'), findsOneWidget);

    await typeInto(tester, vaultField('备份密码'), _backupPassword);
    await tapText(tester, '打开');
    await waitFor(tester, find.text('导入预览'));
    expect(find.text('新加 1 条'), findsOneWidget);
    expect(find.text('给 1 条已有的补上验证码'), findsOneWidget);
    expect(find.text('跳过 1 条（已经有了）'), findsOneWidget);

    await tapText(tester, '导入');
    expect(find.text('导入了 1 条，补上 1 个验证码'), findsOneWidget);
    final data = vaultData(c);
    expect(data.byId('a')!.title, 'Alpha');
    expect(data.byId('g')!.otp, code);
    expect(data.byId('n')!.title, 'New');
    expect(data.byId('x'), isNull);
    await letToastsGo(tester);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('导入：都已经有了 → 没有要导入的', (tester) async {
    final bytes = await backupOf(tester, [testEntry('a', title: 'Alpha')]);
    h.files.pickNext('backup.json', bytes);
    final c = await h.pumpApp(tester, seed: seed);
    await openBackupPage(tester);
    await tapText(tester, '选择文件…');
    await typeInto(tester, vaultField('备份密码'), _backupPassword);
    await tapText(tester, '打开');
    await waitFor(tester, find.text('要导入的都已经有了，没有新的。'));
    await tapText(tester, '知道了');
    expect(find.text('导入预览'), findsNothing);
    expect(vaultData(c).entries, hasLength(2));
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('不认识的文件、更新版本的备份、哪一行不对：说明为什么导入不了', (tester) async {
    h.files.pickNext('photo.png', [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0xff]);
    await h.pumpApp(tester, seed: seed);
    await openBackupPage(tester);
    await tapText(tester, '选择文件…');
    expect(find.text('导入不了'), findsOneWidget);
    expect(find.textContaining('不认识这个文件'), findsOneWidget);
    await tapText(tester, '知道了');

    h.files.pickNext(
      'future.json',
      utf8.encode(jsonEncode({'format': 'mosaic-passwords', 'version': 9})),
    );
    await tapText(tester, '选择文件…');
    expect(find.textContaining('更新版本的 Mosaic 做的'), findsOneWidget);
    await tapText(tester, '知道了');

    // 读文件出错（没权限……）
    h.files.next = PickedImportFile(
      name: 'locked.json',
      length: 10,
      read: () async => throw const FileSystemException('denied'),
    );
    await tapText(tester, '选择文件…');
    expect(find.textContaining('读不了这个文件'), findsOneWidget);
    await tapText(tester, '知道了');

    // 文字文件按栖钥的「一行一个」读：说第几行哪里不对
    h.files.pickNext('notes.txt', utf8.encode('\nhello'));
    await tapText(tester, '选择文件…');
    expect(find.textContaining('第 2 行：'), findsOneWidget);
    await tapText(tester, '知道了');
    expect(find.text('导入不了'), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  group('栖钥', () {
    Future<void> paste(WidgetTester tester, String text) async {
      await tapText(tester, '粘贴…');
      expect(find.text('下一步'), findsOneWidget);
      await typeInto(tester, vaultField('otpauth://totp/…'), text);
      await tapText(tester, '下一步');
    }

    testWidgets('粘贴验证链接、CSV：预览 → 导入；没写分组的放进「栖钥」', (tester) async {
      final c = await h.pumpApp(tester, seed: seed);
      await openBackupPage(tester);
      await paste(
        tester,
        'otpauth://totp/Mail:me%40example.com?secret=$_secretA&issuer=Mail\n'
        'issuer,account,secret,group\n',
      );
      // 第二行是表头（没在第一行），按「服务名称,账号,密钥」读，四格不对
      await waitFor(tester, find.text('导入不了'));
      expect(find.text('第 2 行：CSV 每行要是「服务名称,账号,密钥」'), findsOneWidget);
      await tapText(tester, '知道了');

      await paste(
        tester,
        'otpauth://totp/Mail:me%40example.com?secret=$_secretA&issuer=Mail\n'
        'Bank,me,$_secretB',
      );
      await waitFor(tester, find.text('导入预览'));
      expect(find.text('新加 2 条'), findsOneWidget);
      await tapText(tester, '导入');
      expect(find.text('导入了 2 条'), findsOneWidget);

      final added = vaultData(c).entries.where((e) => e.otp != null).toList();
      expect(added.map((e) => e.title), ['Mail', 'Bank']);
      expect(added.first.username, 'me@example.com');
      expect(added.map((e) => e.group), ['栖钥', '栖钥']);
      expect(added.last.otp, OtpParams(secret: _secretB));
      await letToastsGo(tester);
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

    testWidgets('栖钥加密备份：要栖钥的密码，密码不对留在弹窗里；分组、常用带过来', (tester) async {
      final bytes = await tester.runAsync(
        () => QuietKey.exportEncrypted(
          [
            testEntry('q', title: 'GitHub').copyWith(
              otp: OtpParams(secret: _secretA),
              group: '工作',
              favorite: true,
            ),
          ],
          _backupPassword,
          iterations: vaultTestIterations,
        ),
      );
      h.files.pickNext('QuietKey-加密备份-2026-12-01.json', bytes!);
      final c = await h.pumpApp(tester, seed: seed);
      await openBackupPage(tester);

      await tapText(tester, '选择文件…');
      expect(find.text('输入栖钥的密码'), findsOneWidget);
      expect(find.textContaining('是栖钥加密备份'), findsOneWidget);
      await typeInto(tester, vaultField('备份密码'), 'wrong password');
      await tapText(tester, '打开');
      await waitFor(tester, find.text('备份密码不对，或者文件被改过'));

      await typeInto(tester, vaultField('备份密码'), _backupPassword);
      await tapText(tester, '打开');
      await waitFor(tester, find.text('导入预览'));
      // 已经有一个叫 GitHub、没有验证码的：补上，不新加
      expect(find.text('给 1 条已有的补上验证码'), findsOneWidget);
      await tapText(tester, '导入');
      expect(vaultData(c).byId('g')!.otp, OtpParams(secret: _secretA));
      expect(vaultData(c).entries, hasLength(2));
      await letToastsGo(tester);
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

    testWidgets('导出栖钥加密备份：只带有验证码的；不算备份过', (tester) async {
      final c = await h.pumpApp(
        tester,
        seed: VaultData(
          entries: [
            ...seed.entries,
            testEntry('m', title: 'Mail').copyWith(
              otp: OtpParams(secret: _secretA),
              password: 'login-pw',
            ),
          ],
        ),
      );
      await openBackupPage(tester);
      expect(find.textContaining('有验证码的 1 条'), findsNWidgets(2));

      await tapFinder(tester, find.text('导出…').at(1));
      expect(find.text('栖钥加密备份'), findsWidgets);
      await typeInto(tester, vaultField('备份密码'), _backupPassword);
      await typeInto(tester, vaultField('再输一遍'), _backupPassword);
      await tapText(tester, '导出');
      final name = 'Mosaic 栖钥加密备份 ${today()}.json';
      await waitFor(tester, find.text('已导出：$name'));

      final (savedName, bytes) = h.files.saved.single;
      expect(savedName, name);
      final json = jsonDecode(utf8.decode(bytes)) as Map<String, Object?>;
      expect(json['format'], 'quietkey');
      final accounts = await tester.runAsync(
        () => QuietKey.open(QuietKey.recognize(json)!, _backupPassword),
      );
      expect(accounts!.map((a) => a.title), ['Mail']);
      expect(utf8.decode(bytes), isNot(contains('login-pw')));
      // 栖钥的不带密码，不算备份
      expect(find.text('还没备份过'), findsOneWidget);
      expect(setting(c, AuthenticatorSettingKeys.lastBackupAt), isNull);
      await letToastsGo(tester);
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

    testWidgets('导出验证链接：先提醒没有加密；取消不存，仍然导出存成 txt', (tester) async {
      await h.pumpApp(
        tester,
        seed: VaultData(
          entries: [
            ...seed.entries,
            testEntry(
              'm',
              title: 'Mail',
            ).copyWith(otp: OtpParams(secret: _secretA)),
          ],
        ),
      );
      await openBackupPage(tester);
      await tapFinder(tester, find.text('导出…').at(2));
      expect(find.text('导出没有加密的验证链接？'), findsOneWidget);
      await tapText(tester, '取消');
      expect(h.files.saved, isEmpty);

      await tapFinder(tester, find.text('导出…').at(2));
      await tapText(tester, '仍然导出');
      final name = 'Mosaic 验证链接 ${today()}.txt';
      await waitFor(tester, find.text('已导出：$name'));
      final (savedName, bytes) = h.files.saved.single;
      expect(savedName, name);
      expect(h.files.savedTypes.single, 'text/plain');
      expect(
        utf8.decode(bytes),
        'otpauth://totp/Mail:?secret=$_secretA&issuer=Mail'
        '&algorithm=SHA1&digits=6&period=30\n',
      );
      await letToastsGo(tester);
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

    testWidgets('没有验证码的条目：两个导出都点不了', (tester) async {
      await h.pumpApp(tester, seed: seed);
      await openBackupPage(tester);
      expect(find.textContaining('有验证码的 0 条'), findsNWidgets(2));
      await tapFinder(tester, find.text('导出…').at(1));
      await tapFinder(tester, find.text('导出…').at(2));
      expect(find.text('再输一遍'), findsNothing);
      expect(find.text('导出没有加密的验证链接？'), findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
  });

  group('浏览器', () {
    testWidgets('Chrome 的 CSV：一样的跳过、密码不同的标可能重复、提醒删文件；导入后在「Chrome」分组', (
      tester,
    ) async {
      final c = await h.pumpApp(
        tester,
        seed: VaultData(
          entries: [
            VaultEntry(
              id: 'g',
              createdAt: vaultTestNow,
              updatedAt: vaultTestNow,
              title: 'GitHub',
              username: 'me@example.com',
              password: _browserPassA,
              urls: const ['https://www.github.com'],
            ),
          ],
        ),
      );
      await openBackupPage(tester);
      h.files.pickNext(
        'Chrome 密码.csv',
        utf8.encode(
          'name,url,username,password,note\r\n'
          'github.com,https://github.com/login,me@example.com,$_browserPassA,\r\n'
          'github.com,https://github.com/login,me@example.com,$_browserPassB,\r\n'
          'bank.com,https://bank.com/,me,$_browserPassB,"第一行\r\n第二行"\r\n',
        ),
      );
      await tapText(tester, '选择文件…');
      await waitFor(tester, find.text('导入预览'));
      expect(find.text('新加 2 条'), findsOneWidget);
      expect(find.text('跳过 1 条（已经有了）'), findsOneWidget);
      expect(find.text('其中 1 条可能重复：'), findsOneWidget);
      expect(find.text('github.com · me@example.com'), findsOneWidget);
      expect(find.textContaining('记得把这个文件删掉'), findsOneWidget);
      await tapText(tester, '导入');
      expect(find.text('导入了 2 条'), findsOneWidget);

      final added = vaultData(c).entries.where((e) => e.id != 'g').toList();
      expect(added.map((e) => (e.title, e.username, e.password, e.group)), [
        ('github.com', 'me@example.com', _browserPassB, 'Chrome'),
        ('bank.com', 'me', _browserPassB, 'Chrome'),
      ]);
      expect(added.last.urls, ['https://bank.com/']);
      expect(added.last.notes, '第一行\n第二行');
      // 已有的那条没动
      expect(vaultData(c).byId('g')!.group, '');
      await letToastsGo(tester);
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

    testWidgets('粘贴 Firefox 的 CSV：名称用域名，放进「Firefox」；粘贴的不提醒删文件', (tester) async {
      final c = await h.pumpApp(tester, seed: seed);
      await openBackupPage(tester);
      await tapText(tester, '粘贴…');
      await typeInto(
        tester,
        vaultField('otpauth://totp/…'),
        '"url","username","password","httpRealm","formActionOrigin","guid",'
        '"timeCreated","timeLastUsed","timePasswordChanged"\n'
        '"https://www.mail.example","me","$_browserPassA",,'
        '"https://mail.example","{g}","1","2","3"',
      );
      await tapText(tester, '下一步');
      await waitFor(tester, find.text('导入预览'));
      expect(find.text('新加 1 条'), findsOneWidget);
      expect(find.textContaining('可能重复'), findsNothing);
      expect(find.textContaining('记得把这个文件删掉'), findsNothing);
      await tapText(tester, '导入');

      final added = vaultData(c).entries.last;
      expect(
        (added.title, added.username, added.password, added.group),
        ('mail.example', 'me', _browserPassA, 'Firefox'),
      );
      await letToastsGo(tester);
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
  });

  testWidgets('列表顶上的备份提醒：以后再说就收起；去备份打开导入导出页', (tester) async {
    final c = await h.pumpApp(tester, seed: seed);
    expect(find.textContaining('还没备份过：'), findsOneWidget);
    await tapText(tester, '去备份');
    expect(find.text('上次备份'), findsOneWidget);
    await tapTooltip(tester, '返回');

    await tapTooltip(tester, '以后再说');
    expect(find.textContaining('还没备份过：'), findsNothing);
    expect(
      setting(c, AuthenticatorSettingKeys.backupSnoozedAt),
      vaultTestNow.millisecondsSinceEpoch,
    );
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('超过 30 天没备份：提醒；没有条目：不提醒，空页面能从备份恢复', (tester) async {
    final c = await h.pumpApp(tester, seed: seed);
    await c
        .read(moduleContextProvider(authenticatorModuleId))
        .settings
        .setInt(
          AuthenticatorSettingKeys.lastBackupAt,
          vaultTestNow
              .subtract(const Duration(days: 31))
              .millisecondsSinceEpoch,
        );
    c.invalidate(backupStatusProvider);
    await settleIo(tester);
    expect(find.text('已经超过 30 天没备份了，最近加的、改的还不在备份里'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('还没有条目：不提醒；「从备份恢复」打开导入导出页', (tester) async {
    await h.pumpApp(tester);
    expect(find.textContaining('还没备份过：'), findsNothing);
    await tapText(tester, '从备份恢复');
    expect(find.text('上次备份'), findsOneWidget);
    expect(find.text('还没备份过'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
}
