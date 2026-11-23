import 'dart:io';

import 'package:flutter/gestures.dart' show kDoubleTapMinTime, kSecondaryButton;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/app.dart';
import 'package:mosaic/app/router.dart';
import 'package:mosaic/core/platform/audio_access.dart';
import 'package:mosaic/core/services/media/media_player.dart';
import 'package:mosaic/core/services/media/media_session.dart';
import 'package:mosaic/modules/home/home_module.dart';
import 'package:mosaic/modules/music/music_module.dart';
import 'package:mosaic/modules/music/ui/controllers/music_providers.dart';
import 'package:mosaic/modules/music/ui/controllers/player_providers.dart';
import 'package:mosaic/modules/music/ui/widgets/player_bar.dart';
import 'package:mosaic/modules/music/ui/widgets/player_sheet.dart';
import 'package:mosaic/modules/music/ui/widgets/queue_view.dart';
import 'package:mosaic/modules/settings/settings_module.dart';

import '../../../helpers/app_harness.dart';
import '../../../helpers/fake_media.dart';
import '../../../helpers/io_harness.dart';
import '../music_test_helpers.dart';

class _Granted implements AudioAccessService {
  @override
  Future<AudioAccess> request() async => AudioAccess.granted;

  @override
  Future<bool> openSettings() async => true;
}

void main() {
  late Directory music;
  late FakeMediaPlayer engine;
  late String a, b, c;

  setUp(() {
    final tmp = Directory.systemTemp.createTempSync('mosaic_play_');
    addTearDown(() => tmp.deleteSync(recursive: true));
    music = Directory('${tmp.path}/音乐');
    a = writeTrack(music, 'a.mp3', '晚风停靠|林间信号|海岸线|232000|1').path;
    b = writeTrack(music, '专辑/b.flac', '退潮以后|林间信号|海岸线|251000|1').path;
    c = writeTrack(music, 'c.mp3', '|||').path;
    engine = FakeMediaPlayer();
  });

  /// 打开音乐页并扫好曲库。歌曲按标题排：c、退潮以后、晚风停靠
  Future<ProviderContainer> pumpLibrary(WidgetTester tester) async {
    tester.view.physicalSize =
        const Size(1280, 900) * tester.view.devicePixelRatio;
    addTearDown(tester.view.resetPhysicalSize);
    // 正在放的那首有跳动的音量柱：关掉动画，不然 pumpAndSettle 停不下来
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final container = ProviderContainer(
      overrides: [
        ...testAppOverrides(
          modules: [
            const HomeModule(),
            MusicModule(openDatabase: (_) => memoryDb(), scanRunner: scanHere),
            const SettingsModule(),
          ],
        ),
        audioAccessProvider.overrideWithValue(_Granted()),
        pickMusicFolderProvider.overrideWithValue(
          (_) async => Uri.directory(music.path),
        ),
        mediaPlayerFactoryProvider.overrideWithValue(() => engine),
        mediaSessionProvider.overrideWithValue(FakeMediaSession()),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const MosaicApp()),
    );
    await tester.pumpAndSettle();
    container.read(routerProvider).go('/music');
    await settleIo(tester);
    await tester.tap(find.text('添加音乐文件夹'));
    await settleIo(tester, rounds: 20);
    await tester.pump(const Duration(seconds: 3)); // 让轻提示消失
    return container;
  }

  Finder inBar(String text) => find.descendant(
    of: find.byType(MusicPlayerBar),
    matching: find.text(text),
  );

  testWidgets('手机：点一首就放，整个列表成了队列；播放条出现，点开是控制面板', (tester) async {
    final container = await pumpLibrary(tester);
    expect(find.byType(MusicPlayerBar), findsOneWidget);
    expect(inBar('c'), findsNothing); // 没放过歌：播放条不显示

    await tester.tap(find.text('c'));
    await settleIo(tester);
    expect(engine.calls, contains('open $c'));
    expect(inBar('c'), findsOneWidget);
    final player = container.read(musicPlayerProvider);
    expect([for (final e in player.queue.sequence) e.item.path], [c, b, a]);

    // 点播放条 → 控制面板；下一首、暂停
    await tester.tap(inBar('c'));
    await tester.pumpAndSettle();
    expect(find.byType(PlayerSheet), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byType(PlayerSheet),
        matching: find.bySemanticsLabel('下一首'),
      ),
    );
    await settleIo(tester);
    expect(engine.openedPath, b);
    await tester.tap(
      find.descendant(
        of: find.byType(PlayerSheet),
        matching: find.bySemanticsLabel('暂停'),
      ),
    );
    await tester.pumpAndSettle();
    expect(engine.isPlaying, isFalse);
  });

  testWidgets('手机：「⋯」菜单里「下一首播放」；队列里能看到，能移出', (tester) async {
    final container = await pumpLibrary(tester);
    await tester.tap(find.text('c'));
    await settleIo(tester);

    // 第三行（晚风停靠）的「⋯」
    await tester.tap(find.bySemanticsLabel('更多').at(2));
    await tester.pumpAndSettle();
    await tester.tap(find.text('下一首播放'));
    await tester.pumpAndSettle();
    expect(find.text('下一首就放它'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    final player = container.read(musicPlayerProvider);
    expect(player.queue.upcoming.first.item.path, a);

    // 打开队列
    await tester.tap(inBar('c'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(PlayerSheet),
        matching: find.bySemanticsLabel('播放队列'),
      ),
    );
    await tester.pumpAndSettle();
    final queue = find.byType(QueueView);
    expect(queue, findsOneWidget);
    expect(
      find.descendant(of: queue, matching: find.text('晚风停靠')),
      findsNWidgets(2),
    );
    await tester.tap(
      find.descendant(of: queue, matching: find.bySemanticsLabel('移出队列')).first,
    );
    await tester.pumpAndSettle();
    expect(player.queue.upcoming.length, 2);
    expect(
      find.descendant(of: queue, matching: find.text('晚风停靠')),
      findsOneWidget,
    );
  });

  testWidgets('电脑：双击一行播放；「随机播放」打开随机，「播放全部」从第一首按顺序', (tester) async {
    final container = await pumpLibrary(tester);
    final player = container.read(musicPlayerProvider);

    await tester.tap(find.text('退潮以后'));
    await tester.pump(kDoubleTapMinTime);
    await tester.tap(find.text('退潮以后'));
    await settleIo(tester);
    expect(engine.openedPath, b);
    expect(inBar('退潮以后'), findsOneWidget);

    await tester.tap(find.text('随机播放'));
    await settleIo(tester);
    expect(player.state.value.shuffle, isTrue);
    expect(player.queue.sequence.length, 3);

    await tester.tap(find.text('播放全部'));
    await settleIo(tester);
    expect(player.state.value.shuffle, isFalse);
    expect(engine.openedPath, c);

    // 右键菜单：查看专辑
    await tester.tapAt(
      tester.getCenter(find.text('晚风停靠')),
      buttons: kSecondaryButton,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('查看专辑'));
    await settleIo(tester);
    expect(
      container.read(routerProvider).state.uri.path,
      startsWith('/music/albums/'),
    );
    expect(find.text('播放'), findsWidgets);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
}
