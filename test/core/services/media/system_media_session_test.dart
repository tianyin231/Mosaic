import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/core/services/media/media_session.dart';
import 'package:mosaic/core/services/media/system_media_session.dart';

void main() {
  late MosaicAudioHandler handler;
  late List<MediaCommand> got;

  setUp(() {
    handler = MosaicAudioHandler();
    got = [];
    handler.commands.listen(got.add);
  });

  test('系统按的键变成命令，自己不播放', () async {
    handler.updateState(
      playing: true,
      position: Duration.zero,
      canSkipPrevious: true,
      canSkipNext: true,
    );
    await handler.play();
    await handler.pause();
    await handler.skipToNext();
    await handler.skipToPrevious();
    await handler.seek(const Duration(seconds: 42));
    await handler.stop();
    await pumpEventQueue();
    expect(got.map((c) => c.runtimeType), [
      MediaPlay,
      MediaPause,
      MediaSkipNext,
      MediaSkipPrevious,
      MediaSeek,
      MediaStop,
    ]);
    expect((got[4] as MediaSeek).position, const Duration(seconds: 42));
    // stop 只转告，不自己把通知去掉
    expect(
      handler.playbackState.value.processingState,
      AudioProcessingState.ready,
    );
  });

  test('显示的内容交给系统，封面用文件地址', () {
    handler.showItem(
      const MediaInfo(
        id: '/music/a.flac',
        title: '晚风停靠',
        artist: '林间信号',
        album: '海岸线',
        duration: Duration(minutes: 3, seconds: 52),
        artFile: '/cache/covers/x_l.png',
      ),
    );
    final item = handler.mediaItem.value!;
    expect(item.id, '/music/a.flac');
    expect(item.title, '晚风停靠');
    expect(item.artist, '林间信号');
    expect(item.album, '海岸线');
    expect(item.duration, const Duration(minutes: 3, seconds: 52));
    expect(item.artUri!.scheme, 'file');
    expect(item.artUri!.path, endsWith('x_l.png'));

    handler.showItem(null);
    expect(handler.mediaItem.value, isNull);
  });

  test('播放状态：按钮跟着变，位置交给系统自己往前算', () {
    handler.updateState(
      playing: true,
      position: const Duration(seconds: 10),
      canSkipPrevious: true,
      canSkipNext: true,
    );
    var s = handler.playbackState.value;
    expect(s.playing, isTrue);
    expect(s.processingState, AudioProcessingState.ready);
    expect(s.updatePosition, const Duration(seconds: 10));
    expect(s.controls, [
      MediaControl.skipToPrevious,
      MediaControl.pause,
      MediaControl.skipToNext,
    ]);
    expect(s.androidCompactActionIndices, [0, 1, 2]);
    expect(s.systemActions, contains(MediaAction.seek));

    // 只有一首：没有上一首、下一首
    handler.updateState(
      playing: false,
      position: Duration.zero,
      canSkipPrevious: false,
      canSkipNext: false,
    );
    s = handler.playbackState.value;
    expect(s.controls, [MediaControl.play]);
    expect(s.androidCompactActionIndices, [0]);
  });

  test('clear 去掉通知和媒体卡片', () {
    handler.showItem(const MediaInfo(id: 'a', title: 'a'));
    handler.updateState(
      playing: true,
      position: Duration.zero,
      canSkipPrevious: true,
      canSkipNext: true,
    );
    handler.clearAll();
    expect(handler.mediaItem.value, isNull);
    expect(
      handler.playbackState.value.processingState,
      AudioProcessingState.idle,
    );
    expect(handler.playbackState.value.playing, isFalse);
  });

  test('耳机线控：按一下播放 / 暂停，连按两下下一首，连按三下上一首', () async {
    final h = MosaicAudioHandler(
      multiClickWindow: const Duration(milliseconds: 40),
    );
    final cmds = <MediaCommand>[];
    h.commands.listen(cmds.add);
    Future<void> wait() =>
        Future<void>.delayed(const Duration(milliseconds: 120));

    await h.click();
    await wait();
    h.updateState(
      playing: true,
      position: Duration.zero,
      canSkipPrevious: true,
      canSkipNext: true,
    );
    await h.click();
    await wait();
    await h.click();
    await h.click();
    await wait();
    await h.click();
    await h.click();
    await h.click();
    await wait();
    // 蓝牙耳机的「下一首」键直接是下一首，不用等
    await h.click(MediaButton.next);
    await pumpEventQueue();
    expect(cmds.map((c) => c.runtimeType), [
      MediaPlay,
      MediaPause,
      MediaSkipNext,
      MediaSkipPrevious,
      MediaSkipNext,
    ]);
  });
}
