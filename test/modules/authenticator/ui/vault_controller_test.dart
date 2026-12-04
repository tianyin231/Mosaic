import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';
import 'package:mosaic/core/services/app_paths.dart';
import 'package:mosaic/modules/authenticator/authenticator_module.dart';
import 'package:mosaic/modules/authenticator/data/vault_store.dart';
import 'package:mosaic/modules/authenticator/domain/vault_data.dart';
import 'package:mosaic/modules/authenticator/domain/vault_entry.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/vault_controller.dart';

import '../../../helpers/app_harness.dart';
import '../../../helpers/memory_key_store.dart';

final _now = DateTime.utc(2026, 12, 4, 12);

VaultEntry _e(String id, {String title = '', DateTime? deletedAt}) =>
    VaultEntry(
      id: id,
      createdAt: _now,
      updatedAt: _now,
      title: title,
      deletedAt: deletedAt,
    );

/// 控制器（不画界面）：读、改、写不进去时的提醒、最近删除自动清理、重新开始。
void main() {
  late MemoryKeyStore keys;
  late ProviderContainer container;

  Directory dataDir() =>
      container.read(appPathsProvider).moduleDir('authenticator');

  VaultStore store() =>
      VaultStore(dir: dataDir(), keys: keys, log: Logger('test.authenticator'));

  setUp(() {
    keys = MemoryKeyStore();
    container = ProviderContainer(
      overrides: [
        ...testAppOverrides(modules: [AuthenticatorModule(keyStore: keys)]),
        authenticatorClockProvider.overrideWithValue(() => _now),
      ],
    );
    addTearDown(container.dispose);
  });

  Future<void> seed(VaultData data) async {
    final s = store();
    await s.load();
    await s.save(data);
  }

  Future<VaultState> load() => container.read(vaultControllerProvider.future);

  test('还没存过：空的；存一条后再读得回来', () async {
    final s = await load();
    expect(s.data!.entries, isEmpty);
    final ctrl = container.read(vaultControllerProvider.notifier);
    final entry = ctrl.newEntry().copyWith(title: 'GitHub');
    expect(await ctrl.saveEntry(entry), isTrue);
    final back = await store().load();
    expect(back.data!.byId(entry.id)!.title, 'GitHub');
  });

  test('最近删除里超过 30 天的，打开时彻底删掉并存盘', () async {
    await seed(
      VaultData(
        entries: [
          _e('old', deletedAt: _now.subtract(const Duration(days: 31))),
          _e('new', deletedAt: _now.subtract(const Duration(days: 29))),
          _e('live'),
        ],
      ),
    );
    final s = await load();
    expect([for (final e in s.data!.entries) e.id], ['new', 'live']);
    await container.read(vaultControllerProvider.notifier).retrySave();
    final back = await store().load();
    expect([for (final e in back.data!.entries) e.id], ['new', 'live']);
  });

  test('删除、恢复、彻底删除、清空、常用', () async {
    await seed(VaultData(entries: [_e('a'), _e('b'), _e('c')]));
    await load();
    final ctrl = container.read(vaultControllerProvider.notifier);
    await ctrl.delete('a');
    await ctrl.delete('b');
    VaultData data() => container.read(vaultControllerProvider).value!.data!;
    expect([for (final e in data().trash) e.id], ['a', 'b']);
    await ctrl.restore('a');
    expect(data().byId('a')!.isDeleted, isFalse);
    await ctrl.toggleFavorite('a');
    expect(data().byId('a')!.favorite, isTrue);
    await ctrl.delete('c');
    await ctrl.purge('c');
    expect(data().byId('c'), isNull);
    await ctrl.emptyTrash();
    expect([for (final e in data().entries) e.id], ['a']);
    final back = await store().load();
    expect([for (final e in back.data!.entries) e.id], ['a']);
  });

  test('写不进去（钥匙存不进系统）：内容留在界面上、提醒没存上；好了以后重试能存', () async {
    await load();
    final ctrl = container.read(vaultControllerProvider.notifier);
    keys.failWrites = true;
    expect(await ctrl.saveEntry(_e('a', title: 'A')), isFalse);
    var s = container.read(vaultControllerProvider).value!;
    expect(s.saveFailed, isTrue);
    expect(s.data!.byId('a'), isNotNull);

    keys.failWrites = false;
    expect(await ctrl.retrySave(), isTrue);
    s = container.read(vaultControllerProvider).value!;
    expect(s.saveFailed, isFalse);
    expect((await store().load()).data!.byId('a')!.title, 'A');
  });

  test('钥匙没了：problem；重新开始后是空的、能存', () async {
    await seed(VaultData(entries: [_e('a')]));
    keys.values.clear();
    expect((await load()).problem, VaultProblem.keyMissing);
    final ctrl = container.read(vaultControllerProvider.notifier);
    expect(await ctrl.saveEntry(_e('b')), isFalse); // 打不开时什么都不写
    await ctrl.startOver();
    final s = await load();
    expect(s.data!.entries, isEmpty);
    expect(
      dataDir().listSync().map((f) => f.uri.pathSegments.last),
      contains(startsWith('vault.bin.unreadable-')),
    );
    expect(await ctrl.saveEntry(_e('b')), isTrue);
  });
}
