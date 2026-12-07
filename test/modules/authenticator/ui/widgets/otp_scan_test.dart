import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';

import 'package:mosaic/core/platform/qr_camera.dart';

import '../vault_harness.dart';

/// 测试用的密钥（不能进日志）
const _secret = 'JBSWY3DPEHPK3PXP';
const _link =
    'otpauth://totp/GitHub:me%40example.com?secret=$_secret&issuer=GitHub';
const _phone = Size(400, 800);
final _android = TargetPlatformVariant.only(TargetPlatform.android);

/// 手机相机扫码（P6-7b，ADR-0024）。相机是假的（[FakeQrCamera]）：真的取景、认码只能在手机上试
void main() {
  late VaultHarness h;
  late List<LogRecord> logs;
  late StreamSubscription<LogRecord> logSub;

  setUp(() {
    h = VaultHarness();
    h.camera.supported = true;
    logs = [];
    Logger.root.level = Level.ALL;
    logSub = Logger.root.onRecord.listen(logs.add);
  });

  tearDown(() async {
    await logSub.cancel();
    // 扫出来的内容（密钥）不进日志
    for (final r in logs) {
      expect(r.message, isNot(contains(_secret)));
    }
  });

  final preview = find.byKey(const ValueKey('camera'));

  Future<void> openScanner(WidgetTester tester) async {
    await tapText(tester, '新建');
    await tapText(tester, '添加验证码');
    await tapText(tester, '扫码');
  }

  String secretText(WidgetTester tester) => tester
      .widget<EditableText>(vaultField('粘贴密钥，或 otpauth:// 开头的验证链接'))
      .controller
      .text;

  /// App 切到后台再回来（系统真的会按这个顺序报）
  Future<void> toBackground(WidgetTester tester) async {
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pumpAndSettle();
  }

  /// 相机「看到」二维码：事件下一轮才送到扫码页，再画一帧
  Future<void> see(WidgetTester tester, String text) async {
    h.camera.see(text);
    await tester.pump();
    await tester.pump();
  }

  Future<void> backToApp(WidgetTester tester) async {
    for (final s in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pumpAndSettle();
  }

  testWidgets('扫到网址、谷歌转移账号的：下面提示、接着扫；扫到验证链接：关掉相机、填好、能存', (tester) async {
    final c = await h.pumpApp(tester, size: _phone);
    await openScanner(tester);
    expect(preview, findsOneWidget);
    expect(find.text('把二维码放进框里'), findsOneWidget);
    final session = h.camera.session!;

    await see(tester, 'https://example.com/login');
    expect(find.textContaining('不是验证码'), findsOneWidget);
    expect(find.text('把二维码放进框里'), findsNothing);
    // 一直对着它：提示一直在
    await tester.pump(const Duration(milliseconds: 1500));
    await see(tester, 'https://example.com/login');
    await tester.pump(const Duration(milliseconds: 1500));
    expect(find.textContaining('不是验证码'), findsOneWidget);
    // 移开一会儿：提示消失
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('把二维码放进框里'), findsOneWidget);

    await see(tester, 'otpauth-migration://offline?data=abc');
    expect(find.textContaining('转移账号'), findsOneWidget);
    expect(preview, findsOneWidget);
    expect(session.closed, isFalse);

    await see(tester, _link);
    await tester.pumpAndSettle();
    expect(preview, findsNothing);
    expect(session.closed, isTrue);
    expect(secretText(tester), _secret);
    expect(find.text('已经按验证链接填好了'), findsOneWidget);
    expect(find.text('GitHub'), findsOneWidget);
    expect(find.text('me@example.com'), findsOneWidget);
    await letToastsGo(tester);

    await tapText(tester, '完成');
    final saved = vaultData(c).active.single;
    expect((saved.title, saved.otp!.secret), ('GitHub', _secret));
  }, variant: _android);

  testWidgets('关闭：什么都不填、相机关掉；手电筒开关，没有闪光灯时不变', (tester) async {
    await h.pumpApp(tester, size: _phone);
    await openScanner(tester);
    final session = h.camera.session!;

    await tapTooltip(tester, '手电筒');
    expect(session.torch, isTrue);
    await tapTooltip(tester, '手电筒');
    expect(session.torch, isFalse);
    session.torchWorks = false;
    await tapTooltip(tester, '手电筒');
    expect(session.torch, isFalse);
    // 没开成：按钮还是「关」，再点一次是去开
    session.torchWorks = true;
    await tapTooltip(tester, '手电筒');
    expect(session.torch, isTrue);

    await tapTooltip(tester, '关闭');
    expect(preview, findsNothing);
    expect(session.closed, isTrue);
    expect(secretText(tester), isEmpty);
    expect(find.text('扫码'), findsOneWidget);
  }, variant: _android);

  testWidgets('没有相机的系统：没有「扫码」', (tester) async {
    h.camera.supported = false;
    await h.pumpApp(tester, size: _phone);
    await tapText(tester, '新建');
    await tapText(tester, '添加验证码');
    expect(find.text('扫码'), findsNothing);
    expect(find.text('从图片识别…'), findsOneWidget);
  }, variant: _android);

  testWidgets('没给权限：说明 + 重试；选了「不再询问」：去设置，回来自动再开', (tester) async {
    h.camera.failures.addAll([QrCameraError.denied, null]);
    await h.pumpApp(tester, size: _phone);
    await openScanner(tester);
    expect(find.text('没有相机权限'), findsOneWidget);
    expect(preview, findsNothing);
    await tapText(tester, '重试');
    expect(preview, findsOneWidget);
    expect(h.camera.opens, 2);
    await tapTooltip(tester, '关闭');

    h.camera.failures.add(QrCameraError.permanentlyDenied);
    await tapText(tester, '扫码');
    expect(find.textContaining('不再询问'), findsOneWidget);
    await tapText(tester, '去设置');
    expect(h.camera.settingsOpened, 1);
    // 去系统设置里打开权限，再回来
    await toBackground(tester);
    expect(h.camera.opens, 3);
    await backToApp(tester);
    expect(h.camera.opens, 4);
    expect(preview, findsOneWidget);
  }, variant: _android);

  testWidgets('打不开（被占着）：重试；没有相机：只有说明', (tester) async {
    h.camera.failures.addAll([QrCameraError.failed, QrCameraError.noCamera]);
    await h.pumpApp(tester, size: _phone);
    await openScanner(tester);
    expect(find.text('打不开相机'), findsOneWidget);
    await tapText(tester, '重试');
    expect(find.text('没有找到相机'), findsOneWidget);
    expect(find.text('重试'), findsNothing);
    await tapTooltip(tester, '关闭');
    expect(find.text('没有找到相机'), findsNothing);
  }, variant: _android);

  testWidgets('切到后台：关掉相机（手电筒也灭了）；回来再开', (tester) async {
    await h.pumpApp(tester, size: _phone);
    await openScanner(tester);
    final first = h.camera.session!;
    await tapTooltip(tester, '手电筒');
    expect(first.torch, isTrue);

    await toBackground(tester);
    expect(first.closed, isTrue);
    expect(first.torch, isFalse);
    // 在后台时 Flutter 不画新的一帧，界面上的取景还是旧的，没关系（看不见）

    await backToApp(tester);
    final second = h.camera.session!;
    expect(second, isNot(same(first)));
    expect(second.closed, isFalse);
    expect(preview, findsOneWidget);

    // 新开的相机也能扫
    await see(tester, _link);
    await tester.pumpAndSettle();
    expect(second.closed, isTrue);
    expect(secretText(tester), _secret);
    await letToastsGo(tester);
  }, variant: _android);
}
