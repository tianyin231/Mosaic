import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/modules/music/data/library_database.dart';
import 'package:mosaic/modules/music/domain/library_files.dart';

import '../music_test_helpers.dart';

TracksCompanion row(
  String path, {
  String title = 't',
  int added = 1,
  String root = '/m',
}) => TracksCompanion.insert(
  path: path,
  root: root,
  folder: '/m',
  fileSize: 10,
  modifiedMs: 20,
  title: title,
  durationMs: 1000,
  format: 'mp3',
  trackKey: '$title|||1',
  addedMs: added,
  album: const Value('a'),
);

void main() {
  late LibraryDatabase db;

  setUp(() {
    db = memoryDb();
    addTearDown(db.close);
  });

  test('写入、按 path 更新时保留第一次收录的时间', () async {
    await db.upsertTracks([row('/m/a.mp3', title: '旧', added: 100)]);
    await db.upsertTracks([row('/m/a.mp3', title: '新', added: 999)]);
    final all = await db.select(db.tracks).get();
    expect(all, hasLength(1));
    expect(all.single.title, '新');
    expect(all.single.addedMs, 100);
  });

  test('stamps 给出每个文件的大小和修改时间', () async {
    await db.upsertTracks([row('/m/a.mp3'), row('/m/b.mp3')]);
    expect(await db.stamps(), {
      '/m/a.mp3': const FileStamp(size: 10, modifiedMs: 20),
      '/m/b.mp3': const FileStamp(size: 10, modifiedMs: 20),
    });
  });

  test('按路径删、按曲库文件夹删；很多条也能删', () async {
    await db.upsertTracks([
      for (var i = 0; i < 1200; i++) row('/m/$i.mp3'),
      row('/x/1.mp3', root: '/x'),
    ]);
    await db.removePaths([for (var i = 0; i < 1100; i++) '/m/$i.mp3']);
    expect(await db.trackCount(), 101);
    expect(await db.removeRoot('/x'), 1);
    expect(await db.trackCount(), 100);
  });

  test('watchAll 按标题排序，数据变了会更新', () async {
    final stream = db.watchAll();
    final firsts = <List<String>>[];
    final sub = stream.listen(
      (rows) => firsts.add([for (final r in rows) r.title]),
    );
    await db.upsertTracks([
      row('/m/b.mp3', title: 'b'),
      row('/m/a.mp3', title: 'a'),
    ]);
    await pumpEventQueue();
    expect(firsts.last, ['a', 'b']);
    await sub.cancel();
  });
}
