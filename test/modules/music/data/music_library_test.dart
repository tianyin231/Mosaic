import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/core/log/log.dart';
import 'package:mosaic/core/services/settings/key_value_store.dart';
import 'package:mosaic/core/services/settings/settings.dart';
import 'package:mosaic/modules/music/data/music_library.dart';

import '../music_test_helpers.dart';

void main() {
  late Directory root;
  late MusicLibrary lib;
  late ScopedSettings settings;

  setUp(() {
    root = Directory.systemTemp.createTempSync('mosaic_lib_');
    addTearDown(() => root.deleteSync(recursive: true));
    settings = SettingsService(MemoryKeyValueStore()).scope('music');
    lib = MusicLibrary(
      db: memoryDb(),
      settings: settings,
      coversDir: Directory('${root.path}/covers'),
      log: appLogger('test'),
      runScan: scanHere,
      now: () => DateTime.utc(2026, 11, 22, 8),
    );
    addTearDown(lib.dispose);
  });

  test('加文件夹：保存、扫描、写进数据库、记下扫描结果', () async {
    final music = Directory('${root.path}/music');
    writeTrack(music, 'a.mp3', '晚风停靠|林间信号|海岸线|232000|1');
    writeTrack(music, 'sub/b.mp3', '|||');

    final statuses = <LibraryStatus>[];
    lib.status.addListener(() => statuses.add(lib.status.value));
    expect(await lib.addFolder(music.path), isTrue);
    await lib.rescan();

    expect(lib.folders, [music.path]);
    final rows = await lib.db.select(lib.db.tracks).get();
    expect(rows, hasLength(2));
    final a = rows.firstWhere((r) => r.path.endsWith('a.mp3'));
    expect(a.title, '晚风停靠');
    expect(a.artist, '林间信号');
    expect(a.format, 'mp3');
    expect(a.trackKey, '晚风停靠|林间信号|海岸线|232');
    expect(a.coverFile, isNotNull);
    expect(lib.coverFile(a.coverFile!).existsSync(), isTrue);
    final b = rows.firstWhere((r) => r.path.endsWith('b.mp3'));
    expect(b.title, 'b'); // 没有标题标签：用文件名
    expect(b.folder, endsWith('sub'));

    expect(statuses.any((s) => s.scanning), isTrue);
    expect(lib.status.value.scanning, isFalse);
    expect(settings.getInt(MusicSettingKeys.lastScanCount), 2);
    expect(
      settings.getInt(MusicSettingKeys.lastScanMs),
      DateTime.utc(2026, 11, 22, 8).millisecondsSinceEpoch,
    );
  });

  test('同一个文件夹加两次：第二次返回 false', () async {
    final music = Directory('${root.path}/music')..createSync();
    expect(await lib.addFolder(music.path), isTrue);
    expect(await lib.addFolder('${music.path}/sub'), isFalse);
    await lib.rescan();
  });

  test('移除文件夹：去掉它下面的歌（文件不动）', () async {
    final a = Directory('${root.path}/a');
    final b = Directory('${root.path}/b');
    final fa = writeTrack(a, '1.mp3', 'x|||1000|0');
    writeTrack(b, '2.mp3', 'y|||1000|0');
    await lib.addFolder(a.path);
    await lib.addFolder(b.path);
    await lib.rescan();
    expect(await lib.db.trackCount(), 2);

    await lib.removeFolder(a.path);
    expect(lib.folders, [b.path]);
    expect(await lib.db.trackCount(), 1);
    expect(fa.existsSync(), isTrue);
  });

  test('扫描中又要求扫描：扫完再扫一遍，不会同时跑两个', () async {
    final music = Directory('${root.path}/music');
    writeTrack(music, 'a.mp3', 'a|||1000|0');
    await settings.setStringList(MusicSettingKeys.folders, [music.path]);
    final first = lib.rescan();
    writeTrack(music, 'b.mp3', 'b|||1000|0');
    final second = lib.rescan();
    await first;
    await second;
    expect(await lib.db.trackCount(), 2);
  });

  test('扫描出错：状态标记 failed，不会卡在扫描中', () async {
    final broken = MusicLibrary(
      db: memoryDb(),
      settings: settings,
      coversDir: Directory('${root.path}/covers2'),
      log: appLogger('test'),
      runScan: (_) => Stream.error(StateError('炸了')),
    );
    addTearDown(broken.dispose);
    await settings.setStringList(MusicSettingKeys.folders, ['/nowhere']);
    await broken.rescan();
    expect(broken.status.value.failed, isTrue);
    expect(broken.status.value.scanning, isFalse);
  });
}
