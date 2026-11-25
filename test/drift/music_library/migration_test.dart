// 音乐数据库的迁移测试（铁律 6）。第一次由 drift_dev make-migrations 生成，之后自己维护：
// 每升一版，在下面加一个「旧数据还在」的测试。generated/ 里的文件由 gen.sh 生成，不要手改。
import 'package:drift/drift.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/modules/music/data/library_database.dart';

import 'generated/schema.dart';
import 'generated/schema_v1.dart' as v1;
import 'generated/schema_v2.dart' as v2;

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late SchemaVerifier verifier;

  setUpAll(() {
    verifier = SchemaVerifier(GeneratedHelper());
  });

  // 从每一个旧版本升到每一个新版本，升完的表结构要和那一版的快照完全一样
  group('表结构', () {
    const versions = GeneratedHelper.versions;
    for (final (i, fromVersion) in versions.indexed) {
      group('从 v$fromVersion', () {
        for (final toVersion in versions.skip(i + 1)) {
          test('升到 v$toVersion', () async {
            final schema = await verifier.schemaAt(fromVersion);
            final db = LibraryDatabase(schema.newConnection());
            await verifier.migrateAndValidate(db, toVersion);
            await db.close();
          });
        }
      });
    }
  });

  test('v1 → v2（加收藏和歌单）：曲库里的歌一首不少、一个字不变', () async {
    final oldTracks = [
      for (var i = 0; i < 3; i++)
        v1.TracksData(
          id: i + 1,
          path: '/m/$i.mp3',
          root: '/m',
          folder: '/m',
          fileSize: 100 + i,
          modifiedMs: 200 + i,
          title: '歌 $i',
          artist: i == 0 ? null : '艺人',
          albumArtist: null,
          album: '专辑',
          discNo: 1,
          trackNo: i + 1,
          year: 2020,
          genre: null,
          durationMs: 180000,
          bitrate: 320,
          sampleRate: 44100,
          format: 'mp3',
          coverFile: i == 2 ? 'abc-1.jpg' : null,
          hasLyrics: i == 1 ? 1 : 0,
          trackKey: '歌 $i|艺人|专辑|180',
          addedMs: 300 + i,
        ),
    ];
    final expected = [
      for (final t in oldTracks)
        v2.TracksData(
          id: t.id,
          path: t.path,
          root: t.root,
          folder: t.folder,
          fileSize: t.fileSize,
          modifiedMs: t.modifiedMs,
          title: t.title,
          artist: t.artist,
          albumArtist: t.albumArtist,
          album: t.album,
          discNo: t.discNo,
          trackNo: t.trackNo,
          year: t.year,
          genre: t.genre,
          durationMs: t.durationMs,
          bitrate: t.bitrate,
          sampleRate: t.sampleRate,
          format: t.format,
          coverFile: t.coverFile,
          hasLyrics: t.hasLyrics,
          trackKey: t.trackKey,
          addedMs: t.addedMs,
        ),
    ];

    await verifier.testWithDataIntegrity(
      oldVersion: 1,
      newVersion: 2,
      createOld: v1.DatabaseAtV1.new,
      createNew: v2.DatabaseAtV2.new,
      openTestedDatabase: LibraryDatabase.new,
      createItems: (batch, oldDb) {
        batch.insertAll(oldDb.tracks, oldTracks);
      },
      validateItems: (newDb) async {
        expect(await newDb.select(newDb.tracks).get(), expected);
        expect(await newDb.select(newDb.favorites).get(), isEmpty);
        expect(await newDb.select(newDb.playlists).get(), isEmpty);
      },
    );
  });
}
