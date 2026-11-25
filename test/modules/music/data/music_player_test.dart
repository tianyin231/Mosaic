import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/core/log/log.dart';
import 'package:mosaic/core/services/settings/key_value_store.dart';
import 'package:mosaic/core/services/settings/settings.dart';
import 'package:mosaic/modules/music/data/library_database.dart';
import 'package:mosaic/modules/music/data/music_player.dart';
import 'package:mosaic/modules/music/data/playback_store.dart';
import 'package:mosaic/modules/music/domain/play_queue.dart';

import '../../../helpers/fake_media.dart';
import '../music_test_helpers.dart';

void main() {
  late Directory root;
  late LibraryDatabase db;
  late MemoryKeyValueStore kv;
  late List<FakeMediaPlayer> engines;
  late List<TrackRow> rows;
  late File stateFile;

  MusicPlayer newPlayer({bool engineFails = false}) {
    final p = MusicPlayer(
      createEngine: () {
        if (engineFails) throw StateError('没有 libmpv');
        final e = FakeMediaPlayer();
        engines.add(e);
        return e;
      },
      db: db,
      settings: SettingsService(kv).scope('music'),
      store: PlaybackStore(stateFile, appLogger('test')),
      log: appLogger('test'),
      random: Random(1),
    );
    addTearDown(p.dispose);
    return p;
  }

  FakeMediaPlayer engine() => engines.single;
  List<String> titles(MusicPlayer p) => [
    for (final e in p.queue.sequence) e.item.title,
  ];

  setUp(() async {
    root = Directory.systemTemp.createTempSync('mosaic_player_');
    addTearDown(() => root.deleteSync(recursive: true));
    db = memoryDb();
    addTearDown(db.close);
    kv = MemoryKeyValueStore();
    engines = [];
    stateFile = File('${root.path}/playback.json');
    final names = ['a', 'b', 'c'];
    await db.upsertTracks([
      for (final n in names)
        TracksCompanion.insert(
          path: writeTrack(root, '$n.mp3', n).path,
          root: root.path,
          folder: root.path,
          fileSize: 1,
          modifiedMs: 1,
          title: n,
          durationMs: 200000,
          format: 'mp3',
          trackKey: n,
          addedMs: 1,
        ),
    ]);
    rows = await db.select(db.tracks).get();
    rows.sort((x, y) => x.title.compareTo(y.title));
  });

  test('打开音乐页不加载播放引擎；点了歌才创建', () async {
    final p = newPlayer();
    await p.restore();
    expect(engines, isEmpty);
    await p.playList(rows, start: 1);
    expect(engine().calls, contains('open ${rows[1].path}'));
    expect(p.state.value.track!.title, 'b');
    expect(p.state.value.playing, isTrue);
  });

  test('放完自动下一首；放完整个队列停在最后一首的开头', () async {
    final p = newPlayer();
    await p.playList(rows, start: 1);
    engine().emitCompleted();
    await pumpEventQueue();
    expect(engine().openedPath, rows[2].path);
    engine().emitCompleted();
    await pumpEventQueue();
    expect(p.state.value.track!.title, 'c');
    expect(p.state.value.playing, isFalse);
    expect(p.position.value, Duration.zero);
  });

  test('单曲循环：放完重新放这首；用户点下一首还是换歌', () async {
    final p = newPlayer();
    await p.playList(rows);
    await p.cycleRepeat();
    await p.cycleRepeat();
    expect(p.state.value.repeat, LoopMode.one);
    engine().emitCompleted();
    await pumpEventQueue();
    expect(engine().calls.where((c) => c == 'open ${rows[0].path}').length, 2);
    await p.next();
    expect(engine().openedPath, rows[1].path);
  });

  test('上一首：放了 3 秒以上回到开头，否则换到上一首', () async {
    final p = newPlayer();
    await p.playList(rows, start: 1);
    engine().emitPosition(const Duration(seconds: 10));
    await p.previous();
    expect(engine().calls.last, 'seek 0:00:00.000000');
    expect(p.state.value.track!.title, 'b');
    await p.previous();
    expect(p.state.value.track!.title, 'a');
  });

  test('暂停时切歌：不开始放，也不打开文件；按播放才打开', () async {
    final p = newPlayer();
    await p.playList(rows);
    await p.pause();
    final opened = engine().calls.where((c) => c.startsWith('open')).length;
    await p.next();
    expect(p.state.value.track!.title, 'b');
    expect(p.state.value.playing, isFalse);
    expect(engine().calls.where((c) => c.startsWith('open')).length, opened);
    await p.togglePlay();
    expect(engine().openedPath, rows[1].path);
    expect(p.state.value.playing, isTrue);
  });

  test('文件不见了：提示并跳到下一首；整个队列都放不了就停下', () async {
    final p = newPlayer();
    final problems = <PlaybackProblem>[];
    final sub = p.problems.listen(problems.add);
    addTearDown(sub.cancel);
    File(rows[0].path).deleteSync();
    await p.playList(rows);
    await pumpEventQueue();
    expect(problems.single.track!.title, 'a');
    expect(engine().openedPath, rows[1].path);

    File(rows[1].path).deleteSync();
    File(rows[2].path).deleteSync();
    await p.playList(rows);
    await pumpEventQueue();
    expect(problems, hasLength(4));
    expect(p.state.value.playing, isFalse);
  });

  test('播放器内核加载失败：提示，不崩', () async {
    final p = newPlayer(engineFails: true);
    final problems = <PlaybackProblem>[];
    final sub = p.problems.listen(problems.add);
    addTearDown(sub.cancel);
    await p.playList(rows);
    await pumpEventQueue();
    expect(problems.single.kind, PlaybackProblemKind.engine);
  });

  test('音量、随机、循环记在设置里，下次打开还是这样', () async {
    final p = newPlayer();
    await p.setVolume(0.4);
    await p.setShuffle(true);
    await p.cycleRepeat();
    final p2 = newPlayer();
    expect(p2.state.value.volume, 0.4);
    expect(p2.state.value.shuffle, isTrue);
    expect(p2.state.value.repeat, LoopMode.all);
    await p2.playList(rows);
    expect(engine().calls, contains('volume 0.4'));
  });

  test('「随机播放」打开随机；「播放全部」关掉随机', () async {
    final p = newPlayer();
    await p.playList(rows, shuffle: true);
    expect(p.state.value.shuffle, isTrue);
    await p.playList(rows, shuffle: false);
    expect(p.state.value.shuffle, isFalse);
    expect(titles(p), ['a', 'b', 'c']);
    expect(p.state.value.track!.title, 'a');
  });

  test('队列：下一首播放、加到末尾、移除正在放的、清空接下来', () async {
    final p = newPlayer();
    await p.playNext([rows[2]]); // 空队列：直接开始放
    expect(engine().openedPath, rows[2].path);
    await p.addToQueue([rows[0]]);
    await p.playNext([rows[1]]);
    expect(titles(p), ['c', 'b', 'a']);
    final v = p.state.value.queueVersion;

    await p.remove(p.queue.current!);
    expect(engine().openedPath, rows[1].path);
    expect(p.state.value.queueVersion, greaterThan(v));
    await p.clearUpcoming();
    expect(titles(p), ['b']);
    await p.remove(p.queue.current!);
    expect(p.state.value.track, isNull);
    expect(engine().calls.last, 'stop');
  });

  test('马上放这首：插到正在放的后面并切过去，原来的队列不动；暂停着也开始放', () async {
    final p = newPlayer();
    await p.playNow(rows[1]); // 空队列：直接放
    expect(titles(p), ['b']);
    expect(engine().openedPath, rows[1].path);

    await p.playList([rows[0], rows[2]]);
    await p.pause();
    await p.playNow(rows[1]);
    expect(titles(p), ['a', 'b', 'c']);
    expect(p.state.value.track!.title, 'b');
    expect(p.state.value.playing, isTrue);
  });

  test('restore 调用多次只恢复一次', () async {
    final first = newPlayer();
    await first.playList(rows, start: 1);
    await first.dispose();
    final p = newPlayer();
    await Future.wait([p.restore(), p.restore()]);
    expect(titles(p), ['a', 'b', 'c']);
    expect(identical(p.restore(), p.restore()), isTrue);
  });

  test('记住上次放到哪：恢复队列和位置，不自动开始放；按播放从那里继续', () async {
    final p = newPlayer();
    await p.playList(rows, start: 1);
    engine().emitPosition(const Duration(seconds: 42));
    await p.pause();
    await p.dispose();

    final p2 = newPlayer();
    await p2.restore();
    expect(p2.state.value.track!.title, 'b');
    expect(p2.state.value.playing, isFalse);
    expect(p2.position.value, const Duration(seconds: 42));
    expect(titles(p2), ['a', 'b', 'c']);
    expect(engines, hasLength(1)); // 恢复时没有创建新的引擎
    await p2.togglePlay();
    expect(
      engines.last.calls,
      contains('open ${rows[1].path} @0:00:42.000000'),
    );
  });

  test('恢复时曲库里已经没有的歌被去掉；正在放的那首没了就从下一首开头', () async {
    final p = newPlayer();
    await p.playList(rows, start: 1);
    engine().emitPosition(const Duration(seconds: 42));
    await p.dispose();
    await db.removePaths([rows[1].path]);

    final p2 = newPlayer();
    await p2.restore();
    expect(titles(p2), ['a', 'c']);
    expect(p2.state.value.track!.title, 'c');
    expect(p2.position.value, Duration.zero);
  });

  test('还没恢复完用户就点了歌：不覆盖', () async {
    final p = newPlayer();
    await p.playList(rows, start: 2);
    await p.dispose();

    final p2 = newPlayer();
    final restoring = p2.restore();
    await p2.playList([rows[0]]);
    await restoring;
    expect(titles(p2), ['a']);
  });

  test('拖动进度：没打开文件时记下来，打开后真的跳', () async {
    final p = newPlayer();
    await p.playList(rows);
    await p.seek(const Duration(seconds: 30));
    expect(engine().calls.last, 'seek 0:00:30.000000');
    // 超过总时长截到末尾
    await p.seek(const Duration(hours: 1));
    expect(p.position.value, const Duration(seconds: 200));
  });
}
