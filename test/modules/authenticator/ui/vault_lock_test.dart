import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';

import 'package:mosaic/app/commands/command_palette.dart';
import 'package:mosaic/app/router.dart';
import 'package:mosaic/core/services/app_paths.dart';
import 'package:mosaic/modules/authenticator/data/vault_store.dart';
import 'package:mosaic/modules/authenticator/domain/vault_data.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/vault_lock.dart';

import '../../../helpers/io_harness.dart';
import 'vault_harness.dart';

/// 访问密码（测试里的，不能进日志）
const _pw = 'open-sesame-42';
const _entryPassword = 'hunter2-very-secret';
final _windows = TargetPlatformVariant.only(TargetPlatform.windows);

/// 访问密码（P6-9）：锁屏、解锁、离开多久重新上锁、上锁时关掉弹窗、编辑不丢、
/// 命令面板搜不到、忘了清空重来、读不出时的说明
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
      for (final s in [_pw, _entryPassword]) {
        expect(r.message, isNot(contains(s)));
      }
    }
  });

  final seed = VaultData(
    entries: [
      testEntry(
        'gh',
        title: 'GitHub',
      ).copyWith(username: 'me@example.com', password: _entryPassword),
      testEntry('gl', title: 'GitLab'),
    ],
  );

  final lockedTitle = find.text('「密码」已上锁');
  final passwordField = vaultField('访问密码');

  Future<void> unlockWith(WidgetTester tester, String pw) async {
    await typeInto(tester, passwordField, pw);
    await tapText(tester, '解锁');
  }

  void lifecycle(WidgetTester tester, List<AppLifecycleState> states) {
    for (final s in states) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
  }

  /// 手机切到后台（只报状态，时间不走）
  Future<void> toBackground(WidgetTester tester) async {
    lifecycle(tester, [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]);
    await tester.pump();
  }

  Future<void> backToApp(WidgetTester tester) async {
    lifecycle(tester, [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]);
    await tester.pumpAndSettle();
  }

  testWidgets('设了访问密码：打开就锁着、看不到条目；输错提示并清空；输对了解锁（回车也行）', (tester) async {
    await h.presetAccessPassword(_pw);
    await h.pumpApp(tester, seed: seed);
    expect(lockedTitle, findsOneWidget);
    expect(find.text('GitHub'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('GitHub')), findsNothing);

    await unlockWith(tester, 'open-sesame-41');
    expect(find.text('密码不对'), findsOneWidget);
    expect(tester.widget<EditableText>(passwordField).controller.text, '');
    expect(lockedTitle, findsOneWidget);

    await typeInto(tester, passwordField, _pw);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settleIo(tester);
    expect(lockedTitle, findsNothing);
    expect(find.text('GitHub'), findsOneWidget);
  }, variant: _windows);

  testWidgets('没设访问密码：和以前一样，没有锁屏、没有「上锁」按钮', (tester) async {
    await h.pumpApp(tester, seed: seed);
    expect(lockedTitle, findsNothing);
    expect(find.text('GitHub'), findsOneWidget);
    expect(find.bySemanticsLabel('上锁'), findsNothing);
  }, variant: _windows);

  testWidgets('手机：切到后台不到 5 分钟不锁；超过了回来要输；锁屏不溢出', (tester) async {
    await h.presetAccessPassword(_pw);
    await h.pumpApp(tester, seed: seed, size: const Size(390, 844));
    await unlockWith(tester, _pw);
    expect(find.text('GitHub'), findsOneWidget);

    await toBackground(tester);
    h.now = h.now.add(const Duration(minutes: 4, seconds: 59));
    await backToApp(tester);
    expect(lockedTitle, findsNothing);

    // 在后台时计时器可能不走：回来时按时钟算
    await toBackground(tester);
    h.now = h.now.add(const Duration(minutes: 5));
    await backToApp(tester);
    expect(lockedTitle, findsOneWidget);
    expect(find.text('GitHub'), findsNothing);
    await unlockWith(tester, _pw);
    expect(find.text('GitHub'), findsOneWidget);
  });

  testWidgets('电脑：窗口没在用到了时间就锁上（还看得见的窗口也锁）；设成 1 分钟就 1 分钟', (tester) async {
    await h.presetAccessPassword(_pw);
    final c = await h.pumpApp(tester, seed: seed);
    await unlockWith(tester, _pw);

    lifecycle(tester, [AppLifecycleState.inactive]);
    await tester.pump(const Duration(minutes: 4));
    expect(lockedTitle, findsNothing);
    lifecycle(tester, [AppLifecycleState.resumed]);
    await tester.pump(const Duration(minutes: 10)); // 在用：不锁
    expect(lockedTitle, findsNothing);

    lifecycle(tester, [AppLifecycleState.inactive]);
    await tester.pump(const Duration(minutes: 5));
    expect(lockedTitle, findsOneWidget);
    lifecycle(tester, [AppLifecycleState.resumed]);
    await tester.pumpAndSettle();
    expect(lockedTitle, findsOneWidget);
    await unlockWith(tester, _pw);

    await c.read(relockAfterProvider.notifier).set(RelockAfter.minute1);
    lifecycle(tester, [AppLifecycleState.inactive]);
    await tester.pump(const Duration(minutes: 1));
    expect(lockedTitle, findsOneWidget);
    lifecycle(tester, [AppLifecycleState.resumed]);
    await tester.pumpAndSettle();
  }, variant: _windows);

  testWidgets('上锁时：盖在上面的面板关掉；没存的编辑留着，解锁后接着改', (tester) async {
    await h.presetAccessPassword(_pw);
    await h.pumpApp(tester, seed: seed);
    await unlockWith(tester, _pw);
    await tapText(tester, 'GitHub');
    await tapText(tester, '编辑');
    await typeInto(tester, vaultField('比如 GitHub'), 'GitHub 改了');
    await tapTooltip(tester, '生成密码');
    expect(find.text('使用这个密码'), findsOneWidget);

    lifecycle(tester, [AppLifecycleState.inactive]);
    await tester.pump(const Duration(minutes: 5));
    lifecycle(tester, [AppLifecycleState.resumed]);
    await tester.pumpAndSettle();
    expect(lockedTitle, findsOneWidget);
    expect(find.text('使用这个密码'), findsNothing);
    expect(find.text('GitHub 改了'), findsNothing);

    await unlockWith(tester, _pw);
    expect(find.text('使用这个密码'), findsNothing);
    expect(find.text('GitHub 改了'), findsOneWidget);
    expect(find.text('完成'), findsOneWidget);
  }, variant: _windows);

  testWidgets('「上锁」按钮；锁着时命令面板搜不到条目；搜到以后锁上了也复制不了', (tester) async {
    await h.presetAccessPassword(_pw);
    final c = await h.pumpApp(tester, seed: seed);
    await unlockWith(tester, _pw);
    await tapTooltip(tester, '上锁');
    expect(lockedTitle, findsOneWidget);

    Future<void> search(String q) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(CommandPalette),
          matching: find.byType(EditableText),
        ),
        q,
      );
      await settleIo(tester);
    }

    Finder inPalette(String text) => find.descendant(
      of: find.byType(CommandPalette),
      matching: find.text(text),
    );

    await search('git');
    expect(inPalette('GitHub'), findsNothing);
    expect(inPalette('没有找到「git」'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    await unlockWith(tester, _pw);
    c.read(routerProvider).go('/home');
    await settleIo(tester);
    await search('github');
    expect(inPalette('GitHub'), findsOneWidget);
    // 面板开着时锁上了（比如离开太久）：复制时再看一次
    c.read(vaultLockProvider.notifier).lock();
    await tester.pumpAndSettle();
    // 「密码」不在前面：别的模块里开着的面板不关
    expect(find.byType(CommandPalette), findsOneWidget);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(h.copied, isEmpty);
  }, variant: _windows);

  testWidgets('忘记密码：先说清楚，取消就还锁着；清空后是空的、没有访问密码', (tester) async {
    await h.presetAccessPassword(_pw);
    final c = await h.pumpApp(tester, seed: seed);
    await tapText(tester, '忘记密码？');
    expect(find.text('清空「密码」重来？'), findsOneWidget);
    await tapText(tester, '取消');
    expect(lockedTitle, findsOneWidget);
    expect(h.keys.values, contains(VaultStore.keyName));

    await tapText(tester, '忘记密码？');
    await tapText(tester, '清空');
    await settleIo(tester);
    expect(lockedTitle, findsNothing);
    expect(find.text('还没有密码'), findsOneWidget);
    expect(find.text('GitHub'), findsNothing);
    expect(h.keys.values, isEmpty);
    final dir = c.read(appPathsProvider).moduleDir('authenticator');
    expect(File('${dir.path}/vault.bin').existsSync(), isFalse);
    expect(c.read(vaultLockProvider).value!.enabled, isFalse);
  }, variant: _windows);

  testWidgets('读不出访问密码：说明 + 重试（好了就是锁屏）；看不到条目', (tester) async {
    h.keys.values[VaultStore.accessPasswordKeyName] = Uint8List(3);
    await h.pumpApp(tester, seed: seed);
    expect(find.text('读不出访问密码'), findsOneWidget);
    expect(find.text('GitHub'), findsNothing);
    await tapText(tester, '重试');
    expect(find.text('读不出访问密码'), findsOneWidget);

    await h.presetAccessPassword(_pw);
    await tapText(tester, '重试');
    expect(lockedTitle, findsOneWidget);
    await unlockWith(tester, _pw);
    expect(find.text('GitHub'), findsOneWidget);
  }, variant: _windows);
}
