import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/modules/music/data/library_database.dart';
import 'package:mosaic/modules/music/data/library_index.dart';
import 'package:mosaic/modules/music/data/music_search.dart';

import '../music_test_helpers.dart';

void main() {
  late LibraryDatabase db;

  Future<void> add(String title, String artist, String album) =>
      db.upsertTracks([
        TracksCompanion.insert(
          path: '/m/$title.mp3',
          root: '/m',
          folder: '/m',
          fileSize: 1,
          modifiedMs: 1,
          title: title,
          artist: Value(artist),
          album: Value(album),
          durationMs: 1000,
          format: 'mp3',
          trackKey: title,
          addedMs: 1,
        ),
      ]);

  String name(MusicHit h) => switch (h) {
    SongHit(:final track) => '歌:${track.row.title}',
    AlbumHit(:final album) => '专辑:${album.title}',
    ArtistHit(:final artist) => '艺人:${artist.name}',
  };

  setUp(() async {
    db = memoryDb();
    addTearDown(db.close);
    await add('晚风停靠', '林间信号', '海岸线');
    await add('退潮以后', '林间信号', '海岸线');
    await add('海边的晚风', '白噪声', '夏天');
  });

  Future<List<String>> search(String q, {int limit = 5}) async => [
    for (final h in searchLibrary(
      LibraryIndex.build(await db.allTracks()),
      q,
      limit: limit,
    ))
      name(h),
  ];

  test('名字以搜索词开头的最前，其次包含的，最后只在别的字段里对上的', () async {
    final hits = await search('海');
    expect(hits.take(2), ['歌:海边的晚风', '专辑:海岸线']);
    // 只在专辑名里对上的两首在后面
    expect(hits.skip(2), unorderedEquals(['歌:晚风停靠', '歌:退潮以后']));
    expect(await search('晚风'), ['歌:晚风停靠', '歌:海边的晚风']);
  });

  test('艺人；拼音首字母；空格分开的每个词都要对上', () async {
    expect((await search('林间')).first, '艺人:林间信号');
    expect(await search('wftk'), ['歌:晚风停靠']);
    expect(await search('晚风 白'), ['歌:海边的晚风']);
    expect(await search('  '), isEmpty);
  });

  test('最多 limit 条', () async {
    expect(await search('海', limit: 2), hasLength(2));
  });

  test('MusicSearch：曲库变了重新算', () async {
    final s = MusicSearch(db);
    addTearDown(s.dispose);
    expect(await s.search('新歌'), isEmpty);
    await add('新歌', '某人', '某专辑');
    await pumpEventQueue();
    expect(name((await s.search('新歌')).single), '歌:新歌');
  });
}
