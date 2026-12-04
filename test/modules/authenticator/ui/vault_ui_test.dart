import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';

import 'package:mosaic/app/app.dart';
import 'package:mosaic/app/router.dart';
import 'package:mosaic/core/services/app_paths.dart';
import 'package:mosaic/design/components/text_field.dart';
import 'package:mosaic/modules/authenticator/authenticator_module.dart';
import 'package:mosaic/modules/authenticator/data/vault_store.dart';
import 'package:mosaic/modules/authenticator/domain/totp.dart';
import 'package:mosaic/modules/authenticator/domain/vault_data.dart';
import 'package:mosaic/modules/authenticator/domain/vault_entry.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/entry_clipboard.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/vault_controller.dart';
import 'package:mosaic/modules/authenticator/ui/vault_texts.dart';
import 'package:mosaic/modules/home/home_module.dart';

import '../../../helpers/app_harness.dart';
import '../../../helpers/io_harness.dart';
import '../../../helpers/memory_key_store.dart';

final _now = DateTime.utc(2026, 12, 4, 8, 0, 10);
const _secret = 'JBSWY3DPEHPK3PXP';
const _password = 'hunter2-密码';

String _codeNow() => formatOtpCode(totpCode(OtpParams(secret: _secret), _now));

/// 密码模块的界面（P6-4a）：新建（粘贴验证链接）、详情、复制、编辑、删除和恢复、打不开时重新开始。
void main() {
  late MemoryKeyStore keys;
  late List<String> copied;
  late List<LogRecord> logs;
  late StreamSubscription<LogRecord> logSub;

  setUp(() {
    keys = MemoryKeyStore();
    copied = [];
    logs = [];
    Logger.root.level = Level.ALL;
    logSub = Logger.root.onRecord.listen(logs.add);
  });

  tearDown(() async {
    await logSub.cancel();
    // 日志里不能有密码、密钥、验证码
    for (final r in logs) {
      expect(r.message, isNot(contains(_password)));
      expect(r.message, isNot(contains(_secret)));
      expect(r.message, isNot(contains(_codeNow().replaceAll(' ', ''))));
    }
  });

  Future<ProviderContainer> pumpApp(
    WidgetTester tester, {
    VaultData? seed,
    void Function()? beforeStart,
    Size size = const Size(1280, 900),
  }) async {
    tester.view.physicalSize = size * tester.view.devicePixelRatio;
    addTearDown(tester.view.resetPhysicalSize);
    final container = ProviderContainer(
      overrides: [
        ...testAppOverrides(
          modules: [
            const HomeModule(),
            AuthenticatorModule(keyStore: keys),
          ],
        ),
        authenticatorClockProvider.overrideWithValue(() => _now),
        entryClipboardProvider.overrideWithValue((t) async => copied.add(t)),
      ],
    );
    addTearDown(container.dispose);
    if (seed != null) {
      await tester.runAsync(() async {
        final store = VaultStore(
          dir: container.read(appPathsProvider).moduleDir('authenticator'),
          keys: keys,
          log: Logger('test.seed'),
        );
        await store.load();
        await store.save(seed);
      });
    }
    beforeStart?.call();
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const MosaicApp()),
    );
    await settleIo(tester);
    container.read(routerProvider).go('/authenticator');
    await settleIo(tester);
    return container;
  }

  Finder field(String placeholder) => find.descendant(
    of: find.widgetWithText(AppTextField, placeholder),
    matching: find.byType(EditableText),
  );

  // 往输入框里打字：先滚到看得见的地方（在窗口外面时，测试工具打的字会丢）
  Future<void> type(WidgetTester tester, Finder f, String text) async {
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.enterText(f, text);
    await tester.pumpAndSettle();
  }

  // 表单比窗口长：先滚到看得见的地方再点
  Future<void> tapFinder(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await settleIo(tester);
  }

  Future<void> tapText(WidgetTester tester, String text) =>
      tapFinder(tester, find.text(text).last);

  // 图标按钮按读屏文字找（我们的 Tooltip 来自 material_ui，find.byTooltip 认不出）
  Future<void> tapTooltip(WidgetTester tester, String tooltip) =>
      tapFinder(tester, find.bySemanticsLabel(tooltip).last);

  // 轻提示 2 秒后才消失，等它走完（不然测试结束时还有定时器没走完）
  Future<void> letToastsGo(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  }

  VaultData data(ProviderContainer c) =>
      c.read(vaultControllerProvider).value!.data!;

  VaultEntry entry(String id, {String title = '', bool favorite = false}) =>
      VaultEntry(
        id: id,
        createdAt: _now,
        updatedAt: _now,
        title: title,
        favorite: favorite,
      );

  testWidgets('新建：粘贴验证链接自动填名称、用户名；存好后是详情，验证码和复制', (tester) async {
    final container = await pumpApp(tester);
    expect(find.text('还没有密码'), findsOneWidget);
    await tapText(tester, '新建');
    expect(find.text('新建密码'), findsOneWidget);

    await tapText(tester, '添加验证码');
    await type(
      tester,
      field('粘贴密钥，或 otpauth:// 开头的验证链接'),
      'otpauth://totp/GitHub:me%40example.com?secret=$_secret&issuer=GitHub',
    );
    await settleIo(tester);
    expect(find.text('已经按验证链接填好了'), findsOneWidget);
    expect(find.text('GitHub'), findsOneWidget);
    expect(find.text('me@example.com'), findsOneWidget);
    expect(find.text(_secret), findsOneWidget);

    await type(tester, field('密码'), _password);
    await tapText(tester, '完成');

    // 换成了详情页
    expect(find.text('编辑'), findsOneWidget);
    expect(find.text(_codeNow()), findsOneWidget);
    final saved = data(container).active.single;
    expect(saved.title, 'GitHub');
    expect(saved.username, 'me@example.com');
    expect(saved.password, _password);
    expect(saved.otp!.secret, _secret);

    // 密码是圆点，点眼睛显示
    expect(find.text(_password), findsNothing);
    await tapTooltip(tester, '显示');
    expect(find.text(_password), findsOneWidget);

    await tapTooltip(tester, '复制密码');
    await tapTooltip(tester, '复制验证码');
    expect(copied, [_password, _codeNow().replaceAll(' ', '')]);
    await letToastsGo(tester);

    // 写进了加密文件（文件里看不到明文）
    final file = File(
      '${container.read(appPathsProvider).moduleDir('authenticator').path}'
      '${Platform.pathSeparator}vault.bin',
    );
    expect(file.readAsStringSync(), isNot(contains(_password)));
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('新建：什么都没填不能存；验证码不对时说哪里不对、不存', (tester) async {
    final container = await pumpApp(tester);
    await tapText(tester, '新建');
    await tapText(tester, '完成'); // 不能点
    expect(find.text('新建密码'), findsOneWidget);

    await tapText(tester, '添加验证码');
    await type(tester, field('粘贴密钥，或 otpauth:// 开头的验证链接'), 'JBSWY3DP!');
    await tapText(tester, '完成');
    expect(find.text('密钥只能有字母 A–Z 和数字 2–7'), findsOneWidget);
    expect(data(container).entries, isEmpty);

    // 去掉验证码，只填名称就能存
    await tapText(tester, '去掉验证码');
    await type(tester, field('比如 GitHub'), '只有名字');
    await tapText(tester, '完成');
    expect(data(container).active.single.title, '只有名字');
    expect(find.textContaining('还没填别的内容'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('列表：常用在上；直接显示验证码、点了复制；拼音搜索', (tester) async {
    await pumpApp(
      tester,
      seed: VaultData(
        entries: [
          entry(
            'gh',
            title: 'GitHub',
          ).copyWith(otp: OtpParams(secret: _secret)),
          entry('bank', title: '支付宝'),
          entry('fav', title: 'Zoo', favorite: true),
        ],
      ),
    );
    final titles = [
      for (final t in ['Zoo', 'GitHub', '支付宝'])
        tester.getTopLeft(find.text(t)).dy,
    ];
    expect(titles, orderedEquals([...titles]..sort()));

    await tester.tap(find.text(_codeNow()));
    await settleIo(tester);
    expect(copied, [_codeNow().replaceAll(' ', '')]);

    await type(tester, field('搜索名称、用户名、网址'), 'zfb');
    await tester.pumpAndSettle();
    expect(find.text('支付宝'), findsOneWidget);
    expect(find.text('GitHub'), findsNothing);
    await type(tester, find.byType(EditableText).first, '没有这个');
    await tester.pumpAndSettle();
    expect(find.text('没有找到「没有这个」'), findsOneWidget);
    await letToastsGo(tester);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('编辑：补一个自定义字段；改了又取消会问「放弃修改？」', (tester) async {
    final container = await pumpApp(
      tester,
      seed: VaultData(entries: [entry('a', title: 'Email')]),
    );
    await tapText(tester, 'Email');
    await tapText(tester, '编辑');
    await tapText(tester, '添加字段');
    await type(tester, field('字段名，比如 PIN'), 'PIN');
    await type(tester, field('内容'), '2468');
    await tapTooltip(tester, '内容显示成圆点');
    await tapText(tester, '完成');

    final f = data(container).byId('a')!.fields.single;
    expect((f.label, f.value, f.hidden), ('PIN', '2468', true));
    expect(find.text('PIN'), findsOneWidget);
    expect(find.text('2468'), findsNothing); // 显示成圆点

    // 改了名字又取消：问一下；选「继续编辑」还在表单里，选「放弃修改」回到详情、没存
    await tapText(tester, '编辑');
    await type(tester, find.byType(EditableText).first, '改过的名字');
    await tapText(tester, '取消');
    expect(find.text('放弃修改？'), findsOneWidget);
    await tapText(tester, '继续编辑');
    expect(find.text('完成'), findsOneWidget);
    await tapText(tester, '取消');
    await tapText(tester, '放弃修改');
    expect(find.text('编辑'), findsOneWidget);
    expect(data(container).byId('a')!.title, 'Email');
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('删除进「最近删除」，能恢复、彻底删除', (tester) async {
    final container = await pumpApp(
      tester,
      seed: VaultData(
        entries: [
          entry('a', title: 'Alpha'),
          entry('b', title: 'Beta'),
        ],
      ),
    );
    await tapText(tester, 'Alpha');
    await tapTooltip(tester, '删除');
    expect(find.text('已移到「最近删除」'), findsOneWidget);
    expect(find.text('Alpha'), findsNothing); // 回到列表，已经不在了
    expect(data(container).byId('a')!.isDeleted, isTrue);

    await tapTooltip(tester, '最近删除 · 1');
    expect(find.text('Alpha'), findsOneWidget);
    expect(find.text('30 天后彻底删除'), findsOneWidget);
    await tapText(tester, '恢复');
    expect(data(container).byId('a')!.isDeleted, isFalse);
    expect(find.text('「最近删除」是空的'), findsOneWidget);

    // 真的写文件：在假时钟里不能直接 await，发起后用 settleIo 放行（CONVENTIONS 第 6 节）
    unawaited(container.read(vaultControllerProvider.notifier).delete('b'));
    await settleIo(tester);
    await tapTooltip(tester, '彻底删除');
    expect(find.text('彻底删除「Beta」？'), findsOneWidget);
    await tapText(tester, '彻底删除');
    expect(data(container).byId('b'), isNull);
    await letToastsGo(tester);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('钥匙没了：说明 + 重新开始（问一下，旧文件留着）', (tester) async {
    await pumpApp(
      tester,
      seed: VaultData(entries: [entry('a', title: 'Alpha')]),
      beforeStart: () => keys.values.clear(),
    );
    expect(find.text('找不到保险库的钥匙'), findsOneWidget);
    expect(find.text('Alpha'), findsNothing);
    await tapText(tester, '重新开始');
    expect(find.text('重新开始？'), findsOneWidget);
    await tapText(tester, '重新开始');
    expect(find.text('还没有密码'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('手机：新建、存好（不溢出）', (tester) async {
    final container = await pumpApp(tester, size: const Size(390, 844));
    expect(find.text('密码'), findsWidgets); // 页面自己的大标题
    await tapText(tester, '新建');
    await type(tester, field('比如 GitHub'), '手机上建的');
    await tapText(tester, '添加验证码');
    await tapText(tester, '高级');
    expect(find.text('SHA256'), findsOneWidget);
    await tapText(tester, '完成'); // 验证码是空的
    expect(find.text('填一下密钥'), findsOneWidget);
    await tapText(tester, '去掉验证码');
    await tapText(tester, '完成');
    expect(data(container).active.single.title, '手机上建的');
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
