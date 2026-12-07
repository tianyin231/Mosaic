import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/core/module/module_providers.dart';
import 'package:mosaic/design/components/switch.dart';
import 'package:mosaic/modules/authenticator/authenticator_module.dart';
import 'package:mosaic/modules/authenticator/data/vault_store.dart';
import 'package:mosaic/modules/authenticator/data/vault_store_owner.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/entry_clipboard.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/generator_prefs.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/vault_lock.dart';
import 'package:mosaic/modules/home/home_module.dart';
import 'package:mosaic/modules/settings/settings_module.dart';

import '../../../../helpers/memory_key_store.dart';
import '../../../settings/settings_harness.dart';
import '../vault_harness.dart';

/// 设置页里的「密码」分区：复制后多久清空（P6-5）；访问密码（P6-9）
void main() {
  testWidgets('选 1 分钟、不清空：马上生效，存进设置', (tester) async {
    final c = await pumpSettings(
      tester,
      size: const Size(1280, 3000),
      modules: [
        const HomeModule(),
        AuthenticatorModule(keyStore: MemoryKeyStore()),
        const SettingsModule(),
      ],
    );
    final settings = c
        .read(moduleContextProvider(authenticatorModuleId))
        .settings;
    expect(find.text('复制后清空剪贴板'), findsOneWidget);
    expect(c.read(copyClearAfterProvider), CopyClearAfter.seconds30);

    await tester.tap(find.text('1 分钟'));
    await tester.pumpAndSettle();
    expect(c.read(copyClearAfterProvider), CopyClearAfter.minute1);
    expect(settings.getInt(AuthenticatorSettingKeys.copyClearSeconds), 60);

    await tester.tap(find.text('不清空'));
    await tester.pumpAndSettle();
    expect(c.read(copyClearAfterProvider), CopyClearAfter.never);
    expect(settings.getInt(AuthenticatorSettingKeys.copyClearSeconds), 0);
  });

  testWidgets('访问密码：打开（输两遍）、修改（先输现在的）、重新上锁的时间、关闭（要输对）', (tester) async {
    final keys = MemoryKeyStore();
    final c = await pumpSettings(
      tester,
      size: const Size(1280, 3000),
      modules: [
        const HomeModule(),
        AuthenticatorModule(keyStore: keys),
        const SettingsModule(),
      ],
      overrides: accessPasswordTestOverrides,
    );
    final settings = c
        .read(moduleContextProvider(authenticatorModuleId))
        .settings;
    final lock = c.read(vaultLockProvider.notifier);
    final toggle = inRow('访问密码', find.byType(AppSwitch));
    Future<void> type(String placeholder, String text) =>
        typeInto(tester, vaultField(placeholder), text);
    String text(String placeholder) =>
        tester.widget<EditableText>(vaultField(placeholder)).controller.text;

    expect(find.text('访问密码'), findsOneWidget);
    expect(find.text('修改访问密码'), findsNothing);
    expect(find.text('重新上锁'), findsNothing);

    // 打开：要输两遍，一样才行
    await tapFinder(tester, toggle);
    expect(find.text('设置访问密码'), findsNWidgets(2)); // 标题 + 按钮
    await tapText(tester, '设置访问密码');
    expect(find.text('还没输入密码'), findsOneWidget);
    await type('新的访问密码', '1234');
    await type('再输一遍', '1235');
    await tapText(tester, '设置访问密码');
    expect(find.text('两次输的不一样'), findsOneWidget);
    expect(keys.values, isNot(contains(VaultStore.accessPasswordKeyName)));
    await type('再输一遍', '1234');
    await tapText(tester, '设置访问密码');
    expect(find.text('访问密码设好了'), findsOneWidget);
    expect(keys.values, contains(VaultStore.accessPasswordKeyName));
    expect(c.read(vaultLockProvider).value!.locked, isFalse); // 刚设好，不锁
    expect(tester.widget<AppSwitch>(toggle).value, isTrue);
    await letToastsGo(tester);

    // 重新上锁的时间：默认 5 分钟
    expect(c.read(relockAfterProvider), RelockAfter.minutes5);
    await tapText(tester, '15 分钟');
    expect(c.read(relockAfterProvider), RelockAfter.minutes15);
    expect(settings.getInt(AuthenticatorSettingKeys.relockMinutes), 15);

    // 修改：现在的输错了不改，清掉重输
    await tapText(tester, '修改…');
    await type('现在的访问密码', '0000');
    await type('新的访问密码', 'abcd');
    await type('再输一遍', 'abcd');
    await tapText(tester, '修改访问密码');
    expect(find.text('密码不对'), findsOneWidget);
    expect(text('现在的访问密码'), isEmpty);
    expect(await lock.check('1234'), isTrue);
    await type('现在的访问密码', '1234');
    await tapText(tester, '修改访问密码');
    expect(find.text('访问密码改好了'), findsOneWidget);
    expect(await lock.check('abcd'), isTrue);
    expect(await lock.check('1234'), isFalse);
    await letToastsGo(tester);

    // 关闭：要输对
    await tapFinder(tester, toggle);
    expect(find.text('关闭访问密码'), findsOneWidget);
    await type('现在的访问密码', '1234');
    await tapText(tester, '关闭');
    expect(find.text('密码不对'), findsOneWidget);
    expect(keys.values, contains(VaultStore.accessPasswordKeyName));
    await type('现在的访问密码', 'abcd');
    await tapText(tester, '关闭');
    expect(find.text('访问密码关掉了'), findsOneWidget);
    expect(keys.values, isNot(contains(VaultStore.accessPasswordKeyName)));
    expect(find.text('修改访问密码'), findsNothing);
    expect(tester.widget<AppSwitch>(toggle).value, isFalse);
    await letToastsGo(tester);
  });

  testWidgets('取消、存不进系统的安全存储：开关不变', (tester) async {
    final keys = MemoryKeyStore();
    await pumpSettings(
      tester,
      size: const Size(1280, 3000),
      modules: [
        const HomeModule(),
        AuthenticatorModule(keyStore: keys),
        const SettingsModule(),
      ],
      overrides: accessPasswordTestOverrides,
    );
    final toggle = inRow('访问密码', find.byType(AppSwitch));
    await tapFinder(tester, toggle);
    await tapText(tester, '取消');
    expect(tester.widget<AppSwitch>(toggle).value, isFalse);

    keys.failWrites = true;
    await tapFinder(tester, toggle);
    await typeInto(tester, vaultField('新的访问密码'), '1234');
    await typeInto(tester, vaultField('再输一遍'), '1234');
    await tapText(tester, '设置访问密码');
    expect(find.textContaining('存不进系统的安全存储'), findsOneWidget);
    await tapText(tester, '取消');
    expect(tester.widget<AppSwitch>(toggle).value, isFalse);
    expect(keys.values, isEmpty);
  });
}
