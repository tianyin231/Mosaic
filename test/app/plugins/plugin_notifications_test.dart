import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/app/plugins/plugin_notifications.dart';
import 'package:mosaic/core/services/notifications/system_notifications.dart';
import 'package:mosaic/core/services/settings/key_value_store.dart';
import 'package:mosaic/core/services/settings/settings.dart';

import '../../helpers/notifications.dart';

/// 插件的系统通知：编号、替换、上限、重启以后、清理（P4-4c-1，ADR-0019）
void main() {
  late MemoryKeyValueStore store;
  late FakeSystemNotifications system;
  late DateTime now;

  setUp(() {
    store = MemoryKeyValueStore();
    system = FakeSystemNotifications();
    now = DateTime(2026, 12, 1, 9);
  });

  /// 同一份设置再建一个：相当于 App 重启
  PluginNotifications create() => PluginNotifications(
    system: system,
    settings: SettingsService(store).scope('shell'),
    now: () => now,
  );

  const n = SystemNotification(title: '时间到', source: '番茄钟');

  Future<PluginNotifyResult> later(
    PluginNotifications p,
    String key, {
    String plugin = 'pomodoro',
    Duration after = const Duration(minutes: 25),
  }) => p.send(plugin, key: key, notification: n, at: now.add(after));

  test('马上弹：同一个名字换掉前一条，插件之间各算各的', () async {
    final p = create();
    expect(
      await p.send('pomodoro', key: '', notification: n),
      PluginNotifyResult.sent,
    );
    final first = system.shown.keys.single;
    expect(first, greaterThanOrEqualTo(SystemNotifications.firstFreeId));
    expect(system.shown[first]!.source, '番茄钟');

    await p.send('pomodoro', key: '', notification: n);
    expect(system.shown.keys, [first]);
    await p.send('pomodoro', key: 'other', notification: n);
    await p.send('notes', key: '', notification: n);
    expect(system.shown.keys.toSet(), hasLength(3));
  });

  test('排到以后：排在那个时间；再排一次先取消前一次（Windows 不会自己换掉）', () async {
    final p = create();
    expect(await later(p, 'end'), PluginNotifyResult.sent);
    expect(system.scheduled.single.$3, now.add(const Duration(minutes: 25)));
    expect(system.shown, isEmpty);
    expect(p.pendingCount('pomodoro'), 1);

    await later(p, 'end', after: const Duration(minutes: 5));
    expect(system.scheduled.single.$3, now.add(const Duration(minutes: 5)));
    expect(p.pendingCount('pomodoro'), 1);
  });

  test('已经过了、一秒以内的：马上弹', () async {
    final p = create();
    await later(p, 'a', after: const Duration(minutes: -3));
    await later(p, 'b', after: const Duration(milliseconds: 500));
    expect(system.scheduled, isEmpty);
    expect(system.shown, hasLength(2));
    expect(p.pendingCount('pomodoro'), 0);
  });

  test('取消：不弹了；没有这一条什么都不做', () async {
    final p = create();
    await later(p, 'end');
    await p.cancel('pomodoro', 'end');
    expect(system.scheduled, isEmpty);
    expect(p.pendingCount('pomodoro'), 0);
    await p.cancel('pomodoro', 'nothing');
    await p.cancel('notes', 'end');
    expect(system.cancelled, hasLength(1));
  });

  test('排着的最多 8 条；换掉已有的、到了点的不算', () async {
    final p = create();
    for (var i = 0; i < PluginNotifications.maxScheduled; i++) {
      expect(await later(p, 'k$i'), PluginNotifyResult.sent);
    }
    expect(await later(p, 'one more'), PluginNotifyResult.tooMany);
    expect(await later(p, 'k3'), PluginNotifyResult.sent);
    // 别的插件不受影响
    expect(await later(p, 'k0', plugin: 'notes'), PluginNotifyResult.sent);

    now = now.add(const Duration(minutes: 26));
    expect(p.pendingCount('pomodoro'), 0);
    expect(await later(p, 'one more'), PluginNotifyResult.sent);
  });

  test('马上弹的每分钟最多 5 条，过一分钟又可以', () async {
    final p = create();
    for (var i = 0; i < PluginNotifications.maxShownPerMinute; i++) {
      expect(
        await p.send('pomodoro', key: '$i', notification: n),
        PluginNotifyResult.sent,
      );
    }
    expect(
      await p.send('pomodoro', key: 'x', notification: n),
      PluginNotifyResult.tooFrequent,
    );
    expect(
      await p.send('notes', key: 'x', notification: n),
      PluginNotifyResult.sent,
    );
    // 排的另算
    expect(await later(p, 'end'), PluginNotifyResult.sent);
    now = now.add(const Duration(minutes: 1));
    expect(
      await p.send('pomodoro', key: 'x', notification: n),
      PluginNotifyResult.sent,
    );
  });

  test('排的每分钟最多 30 次（一直在排的插件）', () async {
    final p = create();
    for (var i = 0; i < PluginNotifications.maxSchedulesPerMinute; i++) {
      expect(await later(p, 'end'), PluginNotifyResult.sent);
    }
    expect(await later(p, 'end'), PluginNotifyResult.tooFrequent);
  });

  test('系统里关掉了：返回 off，不算排着的', () async {
    system.enabled = false;
    final p = create();
    expect(await later(p, 'end'), PluginNotifyResult.off);
    expect(
      await p.send('pomodoro', key: '', notification: n),
      PluginNotifyResult.off,
    );
    expect(p.pendingCount('pomodoro'), 0);
  });

  test('App 重启以后：还认得排着的，能取消；新的编号不和旧的撞', () async {
    final before = create();
    await later(before, 'end');
    final id = system.scheduled.single.$1;

    final after = create();
    expect(after.pendingCount('pomodoro'), 1);
    await after.send('notes', key: '', notification: n);
    expect(system.shown.keys.single, isNot(id));
    await after.cancel('pomodoro', 'end');
    expect(system.cancelled, [id]);
    expect(system.scheduled, isEmpty);
  });

  test('cancelAll：只取消这个插件的，记录也删掉', () async {
    final p = create();
    await later(p, 'a');
    await p.send('pomodoro', key: 'b', notification: n);
    await later(p, 'a', plugin: 'notes');
    await p.cancelAll('pomodoro');
    expect(system.scheduled.single.$2, n);
    expect(system.shown, isEmpty);
    expect(create().pendingCount('pomodoro'), 0);
    expect(create().pendingCount('notes'), 1);
    expect(
      store.get('shell.${PluginNotifications.settingsKey}'),
      isNot(contains('pomodoro')),
    );
  });

  test('名字太多：忘掉最久没用的，排着的不忘', () async {
    final p = create();
    await later(p, 'keep');
    for (var i = 0; i < PluginNotifications.maxKeys + 4; i++) {
      now = now.add(const Duration(minutes: 1));
      await p.send('pomodoro', key: 'k$i', notification: n);
    }
    final saved =
        store.get('shell.${PluginNotifications.settingsKey}')! as String;
    expect(RegExp('"plugin":"pomodoro"').allMatches(saved), hasLength(16));
    expect(saved, contains('"key":"keep"'));
    expect(saved, isNot(contains('"key":"k0"')));
  });

  test('启动时：清掉不该有通知的插件留下的；还有记录就先准备好', () async {
    final p = create();
    await later(p, 'a');
    await later(p, 'a', plugin: 'gone');
    await create().startUp({'pomodoro'});
    expect(system.scheduled.single.$1, isNot(system.cancelled.single));
    expect(create().pendingCount('gone'), 0);
    expect(system.prepared, isTrue);

    system.prepared = false;
    await create().startUp({});
    expect(system.scheduled, isEmpty);
    expect(system.prepared, isFalse);
  });

  test('记录坏了：当作没有', () async {
    await store.set('shell.${PluginNotifications.settingsKey}', '{坏的');
    final p = create();
    expect(p.pendingCount('pomodoro'), 0);
    expect(await later(p, 'end'), PluginNotifyResult.sent);
  });

  test('点了通知：认得出是哪个插件', () {
    expect(
      pluginIdFromPayload(pluginNotificationPayload('pomodoro')),
      'pomodoro',
    );
    expect(pluginIdFromPayload('music'), isNull);
  });
}
