import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/core/services/media/audio_focus.dart';
import 'package:mosaic/core/services/media/media_session.dart';
import 'package:mosaic/core/services/media/playback_coordinator.dart';

import '../../../helpers/fake_media.dart';

/// 记下收到了什么
class _Client implements PlaybackClient {
  _Client(this.name);

  final String name;
  final List<String> got = [];

  @override
  void onYield() => got.add('yield');

  @override
  void onMediaCommand(MediaCommand command) =>
      got.add('command ${command.runtimeType}');

  @override
  void onAudioFocus(AudioFocusEvent event) => got.add('focus ${event.name}');

  @override
  String toString() => name;
}

/// 谁在播放：一次只放一个（ADR-0020）
void main() {
  late FakeMediaSession session;
  late FakeAudioFocus focus;
  late PlaybackCoordinator c;
  late _Client music;
  late _Client plugin;

  setUp(() {
    session = FakeMediaSession();
    focus = FakeAudioFocus();
    c = PlaybackCoordinator(session: session, focus: focus);
    addTearDown(c.dispose);
    music = _Client('music');
    plugin = _Client('plugin');
  });

  const info = MediaInfo(id: 'a', title: '歌');

  test('后开始的接管，原来的暂停；自己再要一次不算接管', () async {
    expect(await c.claim(music), isTrue);
    expect(await c.claim(music), isTrue);
    expect(music.got, isEmpty);
    expect(await c.claim(plugin), isTrue);
    expect(c.owner, plugin);
    expect(music.got, ['yield']);
    expect(plugin.got, isEmpty);
    expect(focus.activations, 3);
  });

  test('系统不让出声（打电话）：播放权不变', () async {
    await c.claim(music);
    focus.allow = false;
    expect(await c.claim(plugin), isFalse);
    expect(c.owner, music);
    expect(music.got, isEmpty);
  });

  test('只有拿着播放权的能改系统媒体控制', () async {
    await c.claim(music);
    c.show(plugin, const MediaInfo(id: 'b', title: '插件'));
    c.update(plugin, playing: true, position: Duration.zero);
    c.clear(plugin);
    expect(
      (session.shown, session.playing, session.clearCount),
      (null, null, 0),
    );
    c
      ..show(music, info)
      ..update(music, playing: true, position: Duration.zero);
    expect((session.shown, session.playing), (info, true));
  });

  test('系统的操作、音频焦点只交给拿着的；没人拿着时操作交给默认的', () async {
    c.setDefault(music);
    session.send(const MediaPlay());
    focus.send(AudioFocusEvent.pause);
    expect(music.got, ['command MediaPlay']);

    await c.claim(plugin);
    session.send(const MediaPause());
    focus.send(AudioFocusEvent.becomingNoisy);
    expect(plugin.got, ['command MediaPause', 'focus becomingNoisy']);
    expect(music.got, ['command MediaPlay']);
  });

  test('交出播放权：系统媒体控制去掉；不拿着的交不出；detach 也不再是默认的', () async {
    await c.claim(plugin);
    c
      ..show(plugin, info)
      ..release(music);
    expect(session.shown, info);
    c.release(plugin);
    expect((c.owner, session.shown, session.clearCount), (null, null, 1));

    c.setDefault(music);
    await c.claim(music);
    c.detach(music);
    session.send(const MediaPlay());
    expect(music.got, isEmpty);
    expect(c.owner, isNull);
  });
}
