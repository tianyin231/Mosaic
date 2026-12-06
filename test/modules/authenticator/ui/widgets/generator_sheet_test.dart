import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/core/services/settings/settings.dart';
import 'package:mosaic/modules/authenticator/domain/password_generator.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/generator_prefs.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/generator_sheet.dart';

import '../vault_harness.dart';

/// 密码生成器（P6-4b）：在编辑表单里生成、填进密码框；选项记住；最后一种字符关不掉。
void main() {
  late VaultHarness h;

  setUp(() => h = VaultHarness());

  Future<ProviderContainer> openNew(
    WidgetTester tester, {
    Size size = const Size(1280, 900),
  }) async {
    final container = await h.pumpApp(
      tester,
      size: size,
      overrides: [passwordRandomProvider.overrideWithValue(Random(42))],
    );
    await tapText(tester, '新建');
    return container;
  }

  String passwordText(WidgetTester tester) =>
      tester.widget<EditableText>(vaultField('密码')).controller.text;

  bool hasAny(String text, String set) => text.split('').any(set.contains);

  ScopedSettings settings(ProviderContainer c) =>
      c.read(settingsServiceProvider).scope('authenticator');

  testWidgets('生成、换一个、用这个：填进密码框并显示出来；取消不填', (tester) async {
    await openNew(tester);
    await tapTooltip(tester, '生成密码');
    expect(find.text('使用这个密码'), findsOneWidget);
    expect(find.text('20 位'), findsOneWidget);

    // 取消：密码框还是空的
    await tapText(tester, '取消');
    expect(find.text('使用这个密码'), findsNothing);
    expect(passwordText(tester), isEmpty);

    await tapTooltip(tester, '生成密码');
    String shown() => tester
        .widget<Text>(find.byKey(generatedPasswordKey))
        .textSpan!
        .toPlainText();
    final first = shown();
    expect(first.length, GeneratorOptions.defaultLength);
    await tapTooltip(tester, '换一个');
    final second = shown();
    expect(second, isNot(first));
    await tapText(tester, '使用这个密码');

    final p = passwordText(tester);
    expect(p.length, GeneratorOptions.defaultLength);
    expect(p, second); // 填进去的就是看到的那个
    // 默认：四种字符都有，没有容易看错的
    for (final set in [
      GeneratorChars.upper,
      GeneratorChars.lower,
      GeneratorChars.digits,
      GeneratorChars.symbols,
    ]) {
      expect(hasAny(p, set), isTrue, reason: p);
    }
    expect(hasAny(p, GeneratorChars.lookalikes), isFalse, reason: p);
    // 填进去之后是显示出来的（刚才在生成器里已经看到了）
    expect(tester.widget<EditableText>(vaultField('密码')).obscureText, isFalse);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('选项：关掉符号、拖长度，下次打开还是这样（存进了设置）', (tester) async {
    final container = await openNew(tester);
    await tapTooltip(tester, '生成密码');
    await tapTooltip(tester, '符号（!@#\$ 等）');
    await tester.drag(find.bySemanticsLabel('长度').last, const Offset(2000, 0));
    await tester.pumpAndSettle();
    expect(find.text('64 位'), findsOneWidget);
    await tapText(tester, '使用这个密码');

    final p = passwordText(tester);
    expect(p.length, 64);
    expect(hasAny(p, GeneratorChars.symbols), isFalse, reason: p);
    final s = settings(container);
    expect(s.getBool(AuthenticatorSettingKeys.genSymbols), isFalse);
    expect(s.getInt(AuthenticatorSettingKeys.genLength), 64);

    // 再打开：还是 64 位、没有符号
    await tapTooltip(tester, '生成密码');
    expect(find.text('64 位'), findsOneWidget);
    await tapText(tester, '使用这个密码');
    expect(hasAny(passwordText(tester), GeneratorChars.symbols), isFalse);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('只剩一种字符时它的开关关不掉，提示一下', (tester) async {
    final container = await openNew(tester);
    await tapTooltip(tester, '生成密码');
    expect(find.text('至少要留一种字符'), findsNothing);
    for (final label in ['大写字母（A–Z）', '小写字母（a–z）', '符号（!@#\$ 等）']) {
      await tapTooltip(tester, label);
    }
    expect(find.text('至少要留一种字符'), findsOneWidget);
    await tapTooltip(tester, '数字（0–9）'); // 关不掉
    await tapText(tester, '使用这个密码');

    expect(RegExp(r'^[2-9]{20}$').hasMatch(passwordText(tester)), isTrue);
    final o = container.read(generatorOptionsProvider);
    expect(
      (o.upper, o.lower, o.digits, o.symbols),
      (false, false, true, false),
    );
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('手机：底部弹出、放得下（不溢出），能用', (tester) async {
    await openNew(tester, size: const Size(390, 844));
    await tapTooltip(tester, '生成密码');
    expect(find.text('去掉容易看错的字符'), findsOneWidget);
    await tapText(tester, '使用这个密码');
    expect(passwordText(tester).length, GeneratorOptions.defaultLength);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
