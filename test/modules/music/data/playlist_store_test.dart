import 'package:drift/drift.dart' show ComparableExpr;
import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/modules/music/data/library_database.dart';
import 'package:mosaic/modules/music/data/playlist_store.dart';

import '../music_test_helpers.dart';

void main() {
  late LibraryDatabase db;
  late PlaylistStore store;
  late int clock;
  late int ids;

  setUp(() {
    db = memoryDb();
    addTearDown(db.close);
    clock = 1000;
    ids = 0;
    // 时间每次往后走 1 毫秒；id 按顺序给（真实是 UUID v7，也是按时间排的）
    store = PlaylistStore(
      db,
      now: () => DateTime.fromMillisecondsSinceEpoch(clock++, isUtc: true),
      newId: () => 'id${(ids++).toString().padLeft(4, '0')}',
    );
  });

  List<String> keys(PlaylistInfo p) => [for (final e in p.items) e.trackKey];

  group('收藏', () {
    test('收藏、取消、再收藏：最近收藏的在前；取消只是做标记', () async {
      await store.setFavorite('a', favorite: true);
      await store.setFavorite('b', favorite: true);
      await store.setFavorite('a', favorite: true); // 已经收藏了，不重复
      expect(await store.watchFavorites().first, ['b', 'a']);

      await store.setFavorite('a', favorite: false);
      expect(await store.watchFavorites().first, ['b']);
      final rows = await db.select(db.favorites).get();
      expect(rows, hasLength(2)); // 没有真的删掉（以后同步要用）
      final a = rows.firstWhere((r) => r.trackKey == 'a');
      expect(a.deletedAt, isNotNull);
      expect(a.updatedAt, a.deletedAt);

      await store.setFavorite('a', favorite: true);
      expect(await store.watchFavorites().first, ['a', 'b']);
    });

    test('有两条记录的同一首歌（以后从别的设备同步来）只出现一次', () async {
      await db
          .into(db.favorites)
          .insert(
            FavoritesCompanion.insert(
              id: 'x1',
              trackKey: 'a',
              createdAt: 1,
              updatedAt: 1,
            ),
          );
      await db
          .into(db.favorites)
          .insert(
            FavoritesCompanion.insert(
              id: 'x2',
              trackKey: 'a',
              createdAt: 2,
              updatedAt: 2,
            ),
          );
      expect(await store.watchFavorites().first, ['a']);
      await store.setFavorite('a', favorite: false); // 两条都取消
      expect(await store.watchFavorites().first, isEmpty);
    });
  });

  group('歌单', () {
    test('新建（带歌、去重）、改名、按创建先后排', () async {
      final one = await store.createPlaylist('一', trackKeys: ['a', 'b', 'a']);
      await store.createPlaylist('二');
      await store.renamePlaylist(one, '第一');
      final lists = await store.watchPlaylists().first;
      expect([for (final p in lists) p.name], ['第一', '二']);
      expect(keys(lists[0]), ['a', 'b']);
      expect(lists[1].items, isEmpty);
    });

    test('加歌：加到末尾，已经在里面的跳过，返回加了几首', () async {
      final id = await store.createPlaylist('一', trackKeys: ['a']);
      expect(await store.addToPlaylist(id, ['b', 'a', 'c', 'b']), 2);
      expect(keys((await store.watchPlaylists().first).single), [
        'a',
        'b',
        'c',
      ]);
    });

    test('移出后可以再加回来（排到末尾）', () async {
      final id = await store.createPlaylist('一', trackKeys: ['a', 'b']);
      final first = (await store.watchPlaylists().first).single.items.first;
      await store.removeFromPlaylist([first.id]);
      expect(keys((await store.watchPlaylists().first).single), ['b']);
      expect(await store.addToPlaylist(id, ['a']), 1);
      expect(keys((await store.watchPlaylists().first).single), ['b', 'a']);
    });

    test('挪位置：只改被挪的那一首', () async {
      final id = await store.createPlaylist('一', trackKeys: ['a', 'b', 'c']);
      var items = (await store.watchPlaylists().first).single.items;
      await store.move(id, items[2].id, 0); // c 挪到最前
      items = (await store.watchPlaylists().first).single.items;
      expect([for (final e in items) e.trackKey], ['c', 'a', 'b']);
      final changed = await (db.select(
        db.playlistItems,
      )..where((i) => i.updatedAt.isBiggerThanValue(1000))).get();
      expect([for (final r in changed) r.trackKey], ['c']);
    });

    test('一直插在同一个地方，小数位用完时整个歌单重新编号，顺序不乱', () async {
      final id = await store.createPlaylist(
        '一',
        trackKeys: ['a', 'b', 'c', 'd'],
      );
      // 反复把最后一首挪到第二个位置（第一首后面）
      for (var n = 0; n < 80; n++) {
        final items = (await store.watchPlaylists().first).single.items;
        await store.move(id, items.last.id, 1);
      }
      final items = (await store.watchPlaylists().first).single.items;
      // 每 3 次一个循环：80 次后等于挪了 2 次
      expect([for (final e in items) e.trackKey], ['a', 'c', 'd', 'b']);
      final positions = [for (final e in items) e.position];
      for (var k = 1; k < positions.length; k++) {
        expect(positions[k], greaterThan(positions[k - 1]));
      }
    });

    test('删除歌单：不再出现，记录还在（做了标记）', () async {
      final id = await store.createPlaylist('一', trackKeys: ['a']);
      await store.createPlaylist('二');
      await store.deletePlaylist(id);
      final lists = await store.watchPlaylists().first;
      expect([for (final p in lists) p.name], ['二']);
      final row = await (db.select(
        db.playlists,
      )..where((p) => p.id.equals(id))).getSingle();
      expect(row.deletedAt, isNotNull);
      final items = await db.select(db.playlistItems).get();
      expect(items.single.deletedAt, isNotNull);
    });

    test('歌单变了，watchPlaylists 会发出新的', () async {
      final id = await store.createPlaylist('一');
      final seen = <List<String>>[];
      final sub = store.watchPlaylists().listen(
        (lists) => seen.add(keys(lists.single)),
      );
      addTearDown(sub.cancel);
      await pumpEventQueue();
      await store.addToPlaylist(id, ['a']);
      await pumpEventQueue();
      expect(seen.last, ['a']);
    });
  });
}
