import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mosaic/modules/authenticator/domain/vault_data.dart';
import 'package:mosaic/modules/authenticator/domain/vault_entry.dart';

final _t0 = DateTime.utc(2026, 12, 1);

VaultEntry _entry(String id, {String title = ''}) =>
    VaultEntry(id: id, createdAt: _t0, updatedAt: _t0, title: title);

void main() {
  test('加、改：updatedAt 改成现在，顺序不变', () {
    final t1 = DateTime.utc(2026, 12, 2);
    final t2 = DateTime.utc(2026, 12, 3);
    var data = const VaultData()
        .upsert(_entry('a', title: 'A'), t1)
        .upsert(_entry('b', title: 'B'), t1);
    data = data.upsert(data.byId('a')!.copyWith(title: 'A2'), t2);
    expect([for (final e in data.entries) e.title], ['A2', 'B']);
    expect(data.byId('a')!.updatedAt, t2);
    expect(data.byId('a')!.createdAt, _t0);
    expect(data.byId('b')!.updatedAt, t1);
    expect(data.byId('nope'), isNull);
  });

  test('删除进「最近删除」、恢复、彻底删除、30 天自动清理', () {
    final t1 = DateTime.utc(2026, 12, 2);
    var data = const VaultData()
        .upsert(_entry('a'), _t0)
        .upsert(_entry('b'), _t0)
        .upsert(_entry('c'), _t0);
    data = data.delete('a', t1).delete('b', DateTime.utc(2026, 12, 20));
    expect([for (final e in data.active) e.id], ['c']);
    expect([for (final e in data.trash) e.id], ['a', 'b']);
    expect(data.byId('a')!.deletedAt, t1);

    final restored = data.restore('a', DateTime.utc(2026, 12, 3));
    expect(restored.byId('a')!.isDeleted, isFalse);

    // 清理 12-06 之前删的：12-02 删的 a 清掉，12-20 删的 b 留着
    final cleaned = data.purgeDeletedBefore(DateTime.utc(2026, 12, 6));
    expect([for (final e in cleaned.entries) e.id], ['b', 'c']);
    expect([for (final e in data.purge('c').entries) e.id], ['a', 'b']);
  });

  test('读写 JSON：不认识的顶层字段留着，id 重复报错', () {
    final data = const VaultData().upsert(_entry('a', title: 'A'), _t0);
    final json = jsonDecode(jsonEncode(data.toJson())) as Map<String, Object?>;
    expect(json['schema'], currentVaultSchema);
    json['settings'] = {'sort': 'name'};
    final back = VaultData.fromJson(json);
    expect(back.byId('a')!.title, 'A');
    expect(back.toJson()['settings'], {'sort': 'name'});

    final entries = json['entries']! as List;
    json['entries'] = [...entries, ...entries];
    expect(
      () => VaultData.fromJson(json),
      throwsA(isA<VaultFormatException>()),
    );
    expect(
      () => VaultData.fromJson({'schema': currentVaultSchema}),
      throwsA(isA<VaultFormatException>()),
    );
  });

  group('迁移', () {
    test('现在的 schema：不用迁移', () {
      final r = migrateVaultJson({
        'schema': currentVaultSchema,
        'entries': <Object?>[],
      });
      expect(r.fromSchema, currentVaultSchema);
      expect(r.json['schema'], currentVaultSchema);
    });

    test('一步一步按顺序迁移到最新', () {
      final steps = <String>[];
      final r = migrateVaultJson(
        {'schema': 1, 'entries': <Object?>[], 'log': <Object?>[]},
        current: 3,
        migrations: {
          1: (json) {
            steps.add('1→2');
            return {...json, 'added': true};
          },
          2: (json) {
            steps.add('2→3');
            expect(json['schema'], 2);
            return json;
          },
        },
      );
      expect(steps, ['1→2', '2→3']);
      expect(r.fromSchema, 1);
      expect(r.json['schema'], 3);
      expect(r.json['added'], isTrue);
    });

    test('更新版本存的：不能读也不能写', () {
      expect(
        () => migrateVaultJson({'schema': currentVaultSchema + 1}),
        throwsA(
          isA<VaultTooNewException>().having(
            (e) => e.schema,
            'schema',
            currentVaultSchema + 1,
          ),
        ),
      );
    });

    test('没有 schema、类型不对、缺了一步迁移', () {
      for (final bad in <Object?>[
        null,
        [],
        <String, Object?>{},
        {'schema': '1'},
        {'schema': 0},
      ]) {
        expect(
          () => migrateVaultJson(bad),
          throwsA(isA<VaultFormatException>()),
          reason: '$bad',
        );
      }
      expect(
        () => migrateVaultJson({'schema': 1}, current: 2, migrations: {}),
        throwsStateError,
      );
    });
  });
}
