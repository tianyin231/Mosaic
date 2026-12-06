import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/core/module/module_providers.dart';
import 'package:mosaic/modules/authenticator/authenticator_module.dart';
import 'package:mosaic/modules/authenticator/data/vault_store_owner.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/entry_clipboard.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/generator_prefs.dart';
import 'package:mosaic/modules/home/home_module.dart';
import 'package:mosaic/modules/settings/settings_module.dart';

import '../../../../helpers/memory_key_store.dart';
import '../../../settings/settings_harness.dart';

/// 设置页里的「密码」分区（P6-5）：复制后多久清空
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
}
