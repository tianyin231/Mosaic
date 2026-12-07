import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';

import 'package:mosaic/core/utils/qr_reader.dart';

import '../../../../helpers/io_harness.dart';
import '../../../../helpers/qr_images.dart';
import '../vault_harness.dart';

/// 测试用的密钥（不能进日志）
const _secret = 'JBSWY3DPEHPK3PXP';
const _link =
    'otpauth://totp/GitHub:me%40example.com?secret=$_secret&issuer=GitHub';

/// 验证码卡片里认二维码（P6-7a，ADR-0024）：「粘贴截图」（Windows）、「从图片识别…」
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
    // 认出来的内容（密钥）不进日志
    for (final r in logs) {
      expect(r.message, isNot(contains(_secret)));
    }
  });

  Future<void> openOtpCard(WidgetTester tester) async {
    await tapText(tester, '新建');
    await tapText(tester, '添加验证码');
  }

  Uint8List screenshotOf(String text) =>
      dibOf(grayWithQr(text, width: 600, height: 400, left: 300, top: 60));

  Finder secretField() => vaultField('粘贴密钥，或 otpauth:// 开头的验证链接');

  String secretText(WidgetTester tester) =>
      tester.widget<EditableText>(secretField()).controller.text;

  Future<void> tapAndWait(WidgetTester tester, String button, Finder result) =>
      tapText(tester, button).then((_) => waitFor(tester, result));

  testWidgets('粘贴截图：没有图片、不是验证码、谷歌转移账号的都提示；验证链接填好名称、用户名，能存', (tester) async {
    final c = await h.pumpApp(tester);
    await openOtpCard(tester);

    await tapAndWait(tester, '粘贴截图', find.textContaining('剪贴板里没有图片'));
    await letToastsGo(tester);

    h.clipboardImage.busy = true;
    await tapAndWait(tester, '粘贴截图', find.textContaining('剪贴板被别的程序占着'));
    await letToastsGo(tester);
    h.clipboardImage.busy = false;

    h.clipboardImage.dib = screenshotOf('https://example.com/login');
    await tapAndWait(tester, '粘贴截图', find.textContaining('不是验证码'));
    expect(secretText(tester), isEmpty);
    await letToastsGo(tester);

    h.clipboardImage.dib = screenshotOf('otpauth-migration://offline?data=abc');
    await tapAndWait(tester, '粘贴截图', find.textContaining('转移账号'));
    expect(secretText(tester), isEmpty);
    await letToastsGo(tester);

    // 截图里没有二维码
    h.clipboardImage.dib = dibOf(
      GrayImage(64, 64, Uint8List(64 * 64)..fillRange(0, 64 * 64, 255)),
    );
    await tapAndWait(tester, '粘贴截图', find.textContaining('没找到二维码'));
    await letToastsGo(tester);

    // 只有密钥的二维码（少见）：填进密钥框，名称不动
    h.clipboardImage.dib = screenshotOf('GEZD GNBV GY3T QOJQ');
    await tapText(tester, '粘贴截图');
    await waitFor(tester, find.text('GEZD GNBV GY3T QOJQ'));
    expect(find.text('已经按验证链接填好了'), findsNothing);

    h.clipboardImage.dib = screenshotOf(_link);
    await tapAndWait(tester, '粘贴截图', find.text('已经按验证链接填好了'));
    expect(secretText(tester), _secret);
    expect(find.text('GitHub'), findsOneWidget);
    expect(find.text('me@example.com'), findsOneWidget);

    await tapText(tester, '完成');
    final saved = vaultData(c).active.single;
    expect((saved.title, saved.username), ('GitHub', 'me@example.com'));
    expect(saved.otp!.secret, _secret);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('从图片识别：PNG 里的验证链接填进去；取消什么都不做；不是图片、不是验证码的提示', (tester) async {
    await h.pumpApp(tester);
    await openOtpCard(tester);
    final png = (await tester.runAsync(() => pngWithQr(_link)))!;
    final notOtp = (await tester.runAsync(() => pngWithQr('x')))!;

    // 取消
    await tapText(tester, '从图片识别…');
    expect(secretText(tester), isEmpty);

    h.files.pickImageNext('notes.txt', 'hello'.codeUnits);
    await tapAndWait(tester, '从图片识别…', find.text('读不了这张图片'));
    await letToastsGo(tester);

    // 二维码里是「x」：不是验证码
    h.files.pickImageNext('x.png', notOtp);
    await tapAndWait(tester, '从图片识别…', find.textContaining('不是验证码'));
    await letToastsGo(tester);

    h.files.pickImageNext('qr.png', png);
    await tapAndWait(tester, '从图片识别…', find.text('已经按验证链接填好了'));
    expect(secretText(tester), _secret);
    expect(find.text('GitHub'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('读不了剪贴板图片的系统（安卓）：没有「粘贴截图」，有「从图片识别…」', (tester) async {
    h.clipboardImage.supported = false;
    await h.pumpApp(tester, size: const Size(400, 800));
    await openOtpCard(tester);
    expect(find.text('粘贴截图'), findsNothing);
    expect(find.text('从图片识别…'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
