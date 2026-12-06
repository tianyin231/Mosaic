import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';

import 'package:mosaic/core/module/module_providers.dart';
import 'package:mosaic/modules/authenticator/data/vault_store_owner.dart';
import 'package:mosaic/modules/authenticator/domain/mosaic_backup.dart';
import 'package:mosaic/modules/authenticator/domain/totp.dart';
import 'package:mosaic/modules/authenticator/domain/vault_data.dart';
import 'package:mosaic/modules/authenticator/domain/vault_entry.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/backup_prefs.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/generator_prefs.dart';

import '../../../../helpers/io_harness.dart';
import '../vault_harness.dart';

const _backupPassword = 'backup-pass 备份';

/// 导入导出页（P6-6a）：导出 Mosaic 加密备份（备份密码输两遍）、导入（输密码 → 预览 → 导入）、
/// 导入不了的说明；列表顶上的备份提醒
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

    await tapText(tester, '导出…');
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
      () => MosaicBackup.open(MosaicBackup.fromFile(bytes), _backupPassword),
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
    await tapText(tester, '导出…');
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
    await waitFor(tester, find.text('这份备份里的都已经有了，没有要导入的。'));
    await tapText(tester, '知道了');
    expect(find.text('导入预览'), findsNothing);
    expect(vaultData(c).entries, hasLength(2));
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('不认识的文件、更新版本的备份：说明为什么导入不了', (tester) async {
    h.files.pickNext('notes.txt', utf8.encode('hello'));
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
    expect(find.text('导入不了'), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('列表顶上的备份提醒：以后再说就收起；去备份打开导入导出页', (tester) async {
    final c = await h.pumpApp(tester, seed: seed);
    expect(find.textContaining('还没备份过。'), findsOneWidget);
    await tapText(tester, '去备份');
    expect(find.text('上次备份'), findsOneWidget);
    await tapTooltip(tester, '返回');

    await tapText(tester, '以后再说');
    expect(find.textContaining('还没备份过。'), findsNothing);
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
    expect(find.textContaining('还没备份过。'), findsNothing);
    await tapText(tester, '从备份恢复');
    expect(find.text('上次备份'), findsOneWidget);
    expect(find.text('还没备份过'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
}
