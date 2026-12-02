import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/core/log/log.dart';
import 'package:mosaic/core/services/media/audio_focus.dart';
import 'package:mosaic/core/services/media/media_session.dart';
import 'package:mosaic/core/services/media/playback_coordinator.dart';
import 'package:mosaic/core/services/settings/key_value_store.dart';
import 'package:mosaic/core/services/settings/settings.dart';
import 'package:mosaic/modules/music/data/library_database.dart';
import 'package:mosaic/modules/music/data/music_player.dart';
import 'package:mosaic/modules/music/data/playback_store.dart';
import 'package:mosaic/modules/music/data/system_media_bridge.dart';

import '../../../helpers/fake_media.dart';
import '../music_test_helpers.dart';

void main() {
  late Directory root;
  late LibraryDatabase db;
  late List<TrackRow> rows;
  late FakeMediaPlayer engine;
  late FakeMediaSession session;
  late FakeAudioFocus focus;
  late MusicPlayer player;
  late int firstPlays;
  late PlaybackCoordinator coordinator;
  late SystemMediaBridge bridge;

  setUp(() async {
    root = Directory.systemTemp.createTempSync('mosaic_bridge_');
    addTearDown(() => root.deleteSync(recursive: true));
    db = memoryDb();
    addTearDown(db.close);
    await db.upsertTracks([
      for (final n in ['a', 'b'])
        TracksCompanion.insert(
          path: writeTrack(root, '$n.mp3', n).path,
          root: root.path,
          folder: root.path,
          fileSize: 1,
          modifiedMs: 1,
          title: n,
          artist: const Value('林间信号'),
          durationMs: 200000,
          format: 'mp3',
          trackKey: n,
          addedMs: 1,
          coverFile: Value(n == 'a' ? 'cover-a.jpg' : null),
        ),
    ]);
    rows = await db.select(db.tracks).get()
      ..sort((x, y) => x.title.compareTo(y.title));
    engine = FakeMediaPlayer();
    session = FakeMediaSession();
    focus = FakeAudioFocus();
    firstPlays = 0;
    player = MusicPlayer(
      createEngine: () => engine,
      db: db,
      settings: SettingsService(MemoryKeyValueStore()).scope('music'),
      store: PlaybackStore(File('${root.path}/playback.json'), appLogger('t')),
      log: appLogger('t'),
      beforePlay: () => bridge.claim(),
      random: Random(1),
    );
    coordinator = PlaybackCoordinator(session: session, focus: focus);
    addTearDown(coordinator.dispose);
    bridge = SystemMediaBridge(
      player: player,
      coordinator: coordinator,
      coverPath: (name) => '/covers/$name',
      onFirstPlay: () async => firstPlays++,
    )..start();
    addTearDown(() async {
      await bridge.dispose();
      await player.dispose();
    });
  });

  test('还没放过歌时不打扰系统；放了以后告诉系统歌名、封面、播放状态', () async {
    await player.restore();
    expect(session.shown, isNull);

    await player.playList(rows);
    expect(session.shown!.title, 'a');
    expect(session.shown!.artist, '林间信号');
    expect(session.shown!.artFile, '/covers/cover-a.jpg');
    expect(session.playing, isTrue);
    expect(firstPlays, 1);

    await player.pause();
    expect(session.playing, isFalse);
    await player.next();
    expect(session.shown!.title, 'b');
    expect(session.shown!.artFile, isNull);
    await player.play();
    expect(firstPlays, 1); // 只有第一次
  });

  test('拖进度时告诉系统新的位置（平时系统自己往前走）', () async {
    await player.playList(rows);
    session.position = null;
    engine.emitPosition(const Duration(milliseconds: 300));
    expect(session.position, isNull);
    await player.seek(const Duration(seconds: 90));
    expect(session.position, const Duration(seconds: 90));
  });

  test('通知栏、媒体键、耳机发来的操作', () async {
    await player.playList(rows);
    session.send(const MediaPause());
    await pumpEventQueue();
    expect(engine.isPlaying, isFalse);
    session.send(const MediaPlay());
    await pumpEventQueue();
    expect(engine.isPlaying, isTrue);
    session.send(const MediaSkipNext());
    await pumpEventQueue();
    expect(engine.openedPath, rows[1].path);
    session.send(const MediaSeek(Duration(seconds: 20)));
    await pumpEventQueue();
    expect(engine.calls.last, 'seek 0:00:20.000000');
    // 划掉通知：暂停并去掉通知
    session.send(const MediaStop());
    await pumpEventQueue();
    expect(engine.isPlaying, isFalse);
    expect(session.clearCount, 1);
  });

  test('队列清空：系统那边也去掉', () async {
    await player.playList([rows[0]]);
    await player.remove(player.queue.current!);
    expect(session.clearCount, 1);
  });

  group('音频焦点', () {
    test('来电暂停，挂了接着放；用户自己暂停过就不自动放', () async {
      await player.playList(rows);
      focus.send(AudioFocusEvent.pause);
      await pumpEventQueue();
      expect(engine.isPlaying, isFalse);
      focus.send(AudioFocusEvent.resume);
      await pumpEventQueue();
      expect(engine.isPlaying, isTrue);

      await player.pause();
      focus.send(AudioFocusEvent.pause);
      focus.send(AudioFocusEvent.resume);
      await pumpEventQueue();
      expect(engine.isPlaying, isFalse);
    });

    test('拔耳机马上暂停，之后的「恢复」也不放', () async {
      await player.playList(rows);
      focus.send(AudioFocusEvent.becomingNoisy);
      await pumpEventQueue();
      expect(engine.isPlaying, isFalse);
      focus.send(AudioFocusEvent.resume);
      await pumpEventQueue();
      expect(engine.isPlaying, isFalse);
    });

    test('导航播报时压低音量，结束后恢复；不改设置里的音量', () async {
      await player.setVolume(0.5);
      await player.playList(rows);
      focus.send(AudioFocusEvent.duck);
      await pumpEventQueue();
      expect(engine.volume, closeTo(0.15, 1e-9));
      expect(player.state.value.volume, 0.5);
      focus.send(AudioFocusEvent.unduck);
      await pumpEventQueue();
      expect(engine.volume, 0.5);
    });

    test('系统不让出声（正在打电话）：打开文件但不放', () async {
      focus.allow = false;
      await player.playList(rows);
      expect(engine.openedPath, rows[0].path);
      expect(engine.isPlaying, isFalse);
      expect(focus.activations, 1);
    });
  });

  test('别人接管：暂停，系统媒体控制交出去；拿回来时重新告诉系统（ADR-0020）', () async {
    await player.playList(rows);
    expect(session.shown!.title, 'a');
    final other = _OtherPlayer();
    expect(await coordinator.claim(other), isTrue);
    expect(player.state.value.playing, isFalse);
    // 别人的内容放上去以后，音乐暂停引起的变化不能盖掉
    session.show(const MediaInfo(id: 'x', title: '插件'));
    await player.next();
    expect(session.shown!.title, '插件');
    // 系统的操作交给别人
    session.send(const MediaPlay());
    expect(player.state.value.playing, isFalse);
    expect(other.commands, 1);

    // 回到被接管时那一首再放：系统那边显示的是别人的，要重新告诉它
    await player.previous();
    await player.play();
    expect(coordinator.owner, bridge);
    expect(session.shown!.title, 'a');
    expect(session.playing, isTrue);
  });
}

class _OtherPlayer implements PlaybackClient {
  int commands = 0;

  @override
  void onYield() {}

  @override
  void onMediaCommand(MediaCommand command) => commands++;

  @override
  void onAudioFocus(AudioFocusEvent event) {}
}
