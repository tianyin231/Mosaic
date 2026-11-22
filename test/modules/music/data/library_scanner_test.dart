import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/modules/music/data/library_scanner.dart';
import 'package:mosaic/modules/music/domain/library_files.dart';

import '../music_test_helpers.dart';

void main() {
  late Directory root;
  late Directory covers;

  setUp(() {
    root = Directory.systemTemp.createTempSync('mosaic_scan_');
    covers = Directory('${root.path}/_covers');
    addTearDown(() => root.deleteSync(recursive: true));
  });

  List<ScanEvent> scan(List<String> roots, [Map<String, FileStamp>? known]) {
    final events = <ScanEvent>[];
    runScan(
      ScanRequest(roots: roots, known: known ?? {}, coversDir: covers.path),
      fakeTags,
      events.add,
      batchSize: 2,
    );
    return events;
  }

  List<ScannedTrack> tracksOf(List<ScanEvent> events) => [
    for (final e in events.whereType<ScanBatch>()) ...e.tracks,
  ];

  test('找到子文件夹里的歌，跳过隐藏文件夹和别的文件；分批发出', () {
    final lib = Directory('${root.path}/lib');
    writeTrack(lib, 'a.mp3', '晚风|林间信号|海岸线|232000|1');
    writeTrack(lib, '专辑/b.flac', '退潮|林间信号|海岸线|251000|1');
    writeTrack(lib, '专辑/c.ogg', '|||');
    writeTrack(lib, '.hidden/d.mp3', 'x');
    writeTrack(lib, 'cover.jpg', 'x');

    final events = scan([lib.path]);
    final planned = events.first as ScanPlanned;
    expect(planned.found, 3);
    expect(planned.toRead, 3);
    expect(events.whereType<ScanBatch>().map((b) => b.done), [2, 3]);
    expect(events.last, isA<ScanDone>());

    final tracks = tracksOf(events);
    expect(tracks.map((t) => fileNameOf(t.path)).toSet(), {
      'a.mp3',
      'b.flac',
      'c.ogg',
    });
    expect(tracks.every((t) => t.root == lib.path), isTrue);
    // 同一张专辑的封面只存一份；没有封面的是 null
    final withCover = tracks.where((t) => t.coverFile != null).toList();
    expect(withCover, hasLength(2));
    expect(withCover.map((t) => t.coverFile).toSet(), hasLength(1));
    expect(covers.listSync().whereType<File>(), hasLength(1));
    // 发出去的标签不带封面原图（省内存，图已经写进文件了）
    expect(tracks.every((t) => t.tags.cover == null), isTrue);
  });

  test('标签读不出来的文件照样收录，计入 failed', () {
    final lib = Directory('${root.path}/lib');
    writeTrack(lib, 'bad.mp3', 'bad');
    final events = scan([lib.path]);
    final tracks = tracksOf(events);
    expect(tracks, hasLength(1));
    expect(tracks.single.tags.title, isNull);
    expect((events.last as ScanDone).failed, 1);
  });

  test('第二次扫描：没变的不读，变了的重读，删了的去掉', () {
    final lib = Directory('${root.path}/lib');
    final keep = writeTrack(lib, 'keep.mp3', 'a|||1000|0');
    final change = writeTrack(lib, 'change.mp3', 'b|||1000|0');
    final gone = writeTrack(lib, 'gone.mp3', 'c|||1000|0');
    final first = tracksOf(scan([lib.path]));
    final known = {for (final t in first) t.path: t.stamp};

    change.writeAsStringSync('b2|||2000|0');
    gone.deleteSync();
    final events = scan([lib.path], known);
    final planned = events.first as ScanPlanned;
    expect(planned.toRemove, [gone.path]);
    expect(tracksOf(events).map((t) => t.path), [change.path]);
    expect(tracksOf(events).single.tags.title, 'b2');
    expect(known.containsKey(keep.path), isTrue);
  });

  test('找不到的曲库文件夹（移动硬盘没插）：里面的歌不删', () {
    final lib = Directory('${root.path}/lib');
    writeTrack(lib, 'a.mp3', 'a|||1000|0');
    const stamp = FileStamp(size: 1, modifiedMs: 1);
    final missing = '${root.path}/usb';
    final events = scan(
      [lib.path, missing],
      {'$missing/x.mp3': stamp, '${lib.path}/old.mp3': stamp},
    );
    final planned = events.first as ScanPlanned;
    expect(planned.missingRoots, [missing]);
    expect(planned.toRemove, ['${lib.path}/old.mp3']);
  });
}
