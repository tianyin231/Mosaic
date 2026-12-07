import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/commands/command_palette.dart';
import 'package:mosaic/app/router.dart';
import 'package:mosaic/design/components/list_tile.dart';
import 'package:mosaic/modules/authenticator/domain/password_generator.dart';
import 'package:mosaic/modules/authenticator/domain/totp.dart';
import 'package:mosaic/modules/authenticator/domain/vault_data.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/generator_prefs.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/vault_controller.dart';

import '../../../helpers/io_harness.dart';
import 'vault_harness.dart';

const _secret = 'JBSWY3DPEHPK3PXP';
const _password = 'hunter2-very-secret';
final _code = totpCode(OtpParams(secret: _secret), vaultTestNow);
const _narrow = Size(700, 900);
final _windows = TargetPlatformVariant.only(TargetPlatform.windows);

/// 命令面板里的「密码」（P6-8）：搜条目、打开、复制密码和验证码；「新建密码」「生成一个密码」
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
    for (final r in logs) {
      for (final s in [_password, _secret, _code]) {
        expect(r.message, isNot(contains(s)));
      }
    }
  });

  final seed = VaultData(
    entries: [
      testEntry('gh', title: 'GitHub').copyWith(
        username: 'me@example.com',
        password: _password,
        otp: OtpParams(secret: _secret),
      ),
      testEntry('gl', title: 'GitLab').copyWith(password: 'gitlab-pass'),
      testEntry('old', title: 'GitOld').copyWith(deletedAt: vaultTestNow),
      testEntry('x', title: 'Unrelated'),
    ],
  );

  Finder inPalette(Finder f) =>
      find.descendant(of: find.byType(CommandPalette), matching: f);

  Future<void> keys(
    WidgetTester tester,
    LogicalKeyboardKey key, {
    bool shift = false,
  }) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(key);
    if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
  }

  Future<void> search(WidgetTester tester, String query) async {
    await keys(tester, LogicalKeyboardKey.keyK);
    await tester.enterText(inPalette(find.byType(EditableText)), query);
    await settleIo(tester);
  }

  // 列表里选中的那一行（两栏时）
  Finder selectedRow(String title) => find.byWidgetPredicate(
    (w) => w is AppListTile && w.selected && w.title == title,
  );

  testWidgets('搜到：名字、用户名，不搜最近删除的；结果里没有密码和验证码', (tester) async {
    await h.pumpApp(tester, seed: seed);
    await search(tester, 'git');
    expect(inPalette(find.text('GitHub')), findsOneWidget);
    expect(inPalette(find.text('me@example.com')), findsOneWidget);
    expect(inPalette(find.text('GitLab')), findsOneWidget);
    expect(inPalette(find.text('GitOld')), findsNothing);
    expect(inPalette(find.text('Unrelated')), findsNothing);
    expect(inPalette(find.textContaining(_password)), findsNothing);
    expect(inPalette(find.textContaining(_code.substring(0, 3))), findsNothing);
    // 拼音、首字母和列表一样能搜（这里只验证能搜到东西）
    await tester.enterText(inPalette(find.byType(EditableText)), 'unrel');
    await settleIo(tester);
    expect(inPalette(find.text('Unrelated')), findsOneWidget);
  }, variant: _windows);

  testWidgets('Ctrl+C 复制密码、Ctrl+Shift+C 复制验证码（安全的剪贴板，提示什么时候清）', (tester) async {
    await h.pumpApp(tester, seed: seed);
    await search(tester, 'github');
    await keys(tester, LogicalKeyboardKey.keyC);
    expect(h.copied, [_password]);
    expect(find.byType(CommandPalette), findsNothing);
    expect(find.text('已复制密码，30 秒后清空'), findsOneWidget);
    await letToastsGo(tester);

    await search(tester, 'github');
    await keys(tester, LogicalKeyboardKey.keyC, shift: true);
    expect(h.copied, [_password, _code]);
    expect(find.text('已复制验证码，30 秒后清空'), findsOneWidget);
    await letToastsGo(tester);

    // 没有验证码的条目没有「复制验证码」
    await search(tester, 'gitlab');
    expect(find.bySemanticsLabel('复制验证码（Ctrl Shift C）'), findsNothing);
    await tester.tap(find.bySemanticsLabel('复制密码（Ctrl C）'));
    await tester.pumpAndSettle();
    expect(h.copied.last, 'gitlab-pass');
    await letToastsGo(tester);
  }, variant: _windows);

  testWidgets('复制时才取：搜到以后改了密码，复制的是新的', (tester) async {
    final c = await h.pumpApp(tester, seed: seed);
    await search(tester, 'gitlab');
    // 面板开着时数据变了（这里直接改）
    final e = vaultData(c).byId('gl')!;
    await tester.runAsync(
      () => c
          .read(vaultControllerProvider.notifier)
          .saveEntry(e.copyWith(password: 'changed-pass')),
    );
    await keys(tester, LogicalKeyboardKey.keyC);
    expect(h.copied, ['changed-pass']);
    await letToastsGo(tester);
  }, variant: _windows);

  testWidgets('回车打开：宽窗口在右边显示；窄窗口推入条目页（从别的模块也行）', (tester) async {
    final c = await h.pumpApp(tester, seed: seed);
    await search(tester, 'gitlab');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settleIo(tester);
    expect(selectedRow('GitLab'), findsOneWidget);
    expect(find.text('编辑'), findsOneWidget); // 右边的详情

    tester.view.physicalSize = _narrow * tester.view.devicePixelRatio;
    c.read(routerProvider).go('/home');
    await settleIo(tester);
    await search(tester, 'github');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settleIo(tester);
    expect(find.bySemanticsLabel('返回'), findsOneWidget); // 推进来的条目页
    expect(find.text('me@example.com'), findsOneWidget);
    await tapTooltip(tester, '返回');
    expect(find.text('GitLab'), findsOneWidget); // 回到列表
  }, variant: _windows);

  testWidgets('「生成一个密码」照生成器上次的选项，直接复制；「新建密码」打开表单', (tester) async {
    final c = await h.pumpApp(tester, seed: seed);
    await tester.runAsync(
      () => c
          .read(generatorOptionsProvider.notifier)
          .set(
            const GeneratorOptions(
              length: 12,
              upper: false,
              digits: false,
              symbols: false,
            ),
          ),
    );
    await search(tester, '生成');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settleIo(tester);
    expect(h.copied.single, matches(RegExp(r'^[a-z]{12}$')));
    expect(find.text('已复制新密码，30 秒后清空'), findsOneWidget);
    await letToastsGo(tester);

    await search(tester, '新建密码');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settleIo(tester);
    expect(find.text('新建密码'), findsOneWidget); // 表单的标题
    expect(find.text('完成'), findsOneWidget);
  }, variant: _windows);

  testWidgets('保险库打不开（钥匙没了）：搜不到，不出错', (tester) async {
    await h.pumpApp(
      tester,
      seed: seed,
      beforeStart: () => h.keys.values.clear(),
    );
    await search(tester, 'git');
    expect(inPalette(find.text('GitHub')), findsNothing);
    expect(inPalette(find.text('没有找到「git」')), findsOneWidget);
  }, variant: _windows);
}
