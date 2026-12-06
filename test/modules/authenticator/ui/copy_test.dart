import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/core/module/module_providers.dart';
import 'package:mosaic/modules/authenticator/data/vault_store_owner.dart';
import 'package:mosaic/modules/authenticator/domain/vault_data.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/entry_clipboard.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/generator_prefs.dart';

import 'vault_harness.dart';

const _password = 'hunter2-密码';

/// 安全的复制（P6-5）：条目里的复制走安全剪贴板，带上设置里的清空时间；提示里说多久后清空；
/// 复制不上时提示。原生那一层见 test/core/platform/secure_clipboard_test.dart。
void main() {
  late VaultHarness h;

  setUp(() => h = VaultHarness());

  final seed = VaultData(
    entries: [testEntry('a', title: 'Alpha').copyWith(password: _password)],
  );

  Future<void> copyPassword(WidgetTester tester) async {
    await tapTooltip(tester, '复制密码');
  }

  testWidgets('默认 30 秒后清空，提示里说出来', (tester) async {
    await h.pumpApp(tester, seed: seed);
    await tapText(tester, 'Alpha');
    await copyPassword(tester);
    expect(h.copied, [_password]);
    expect(h.clipboard.clearAfters, [const Duration(seconds: 30)]);
    expect(find.text('已复制密码，30 秒后清空'), findsOneWidget);
    await letToastsGo(tester);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('改成 1 分钟、不清空：复制跟着变，存进设置', (tester) async {
    final c = await h.pumpApp(tester, seed: seed);
    await tapText(tester, 'Alpha');
    final settings = c
        .read(moduleContextProvider(authenticatorModuleId))
        .settings;

    await c.read(copyClearAfterProvider.notifier).set(CopyClearAfter.minute1);
    await copyPassword(tester);
    expect(h.clipboard.clearAfters.last, const Duration(minutes: 1));
    expect(find.text('已复制密码，1 分钟后清空'), findsOneWidget);
    expect(settings.getInt(AuthenticatorSettingKeys.copyClearSeconds), 60);
    await letToastsGo(tester);

    await c.read(copyClearAfterProvider.notifier).set(CopyClearAfter.never);
    await copyPassword(tester);
    expect(h.clipboard.clearAfters.last, isNull);
    expect(find.text('已复制密码'), findsOneWidget);
    expect(settings.getInt(AuthenticatorSettingKeys.copyClearSeconds), 0);
    await letToastsGo(tester);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('复制不上：提示再试一次', (tester) async {
    h.clipboard.succeed = false;
    await h.pumpApp(tester, seed: seed);
    await tapText(tester, 'Alpha');
    await copyPassword(tester);
    expect(h.copied, isEmpty);
    expect(find.text('没复制上，再试一次'), findsOneWidget);
    expect(find.textContaining('已复制'), findsNothing);
    await letToastsGo(tester);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  test('设置里存的秒数不认识时用 30 秒', () {
    expect(CopyClearAfter.fromSeconds(null), CopyClearAfter.seconds30);
    expect(CopyClearAfter.fromSeconds(45), CopyClearAfter.seconds30);
    expect(CopyClearAfter.fromSeconds(60), CopyClearAfter.minute1);
    expect(CopyClearAfter.fromSeconds(0), CopyClearAfter.never);
    expect(CopyClearAfter.never.duration, isNull);
  });
}
