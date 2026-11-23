import 'dart:async';
import 'dart:io';

import 'package:flutter/gestures.dart' show kDoubleTapMinTime, kSecondaryButton;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/app.dart';
import 'package:mosaic/app/router.dart';
import 'package:mosaic/app/shell/side_nav.dart';
import 'package:mosaic/core/platform/audio_access.dart';
import 'package:mosaic/core/services/media/media_player.dart';
import 'package:mosaic/core/services/media/media_session.dart';
import 'package:mosaic/modules/home/home_module.dart';
import 'package:mosaic/modules/music/music_module.dart';
import 'package:mosaic/modules/music/ui/controllers/music_providers.dart';
import 'package:mosaic/modules/music/ui/controllers/player_providers.dart';
import 'package:mosaic/modules/music/ui/widgets/player_bar.dart';
import 'package:mosaic/design/tokens/motion.dart';
import 'package:mosaic/modules/music/ui/controllers/browse_providers.dart';
import 'package:mosaic/modules/music/ui/pages/now_playing_page.dart';
import 'package:mosaic/modules/music/ui/pages/now_playing_route.dart';
import 'package:mosaic/modules/music/ui/widgets/track_cover.dart';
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
    // 晚风停靠有同名歌词，别的歌没有
    writeTrack(music, 'a.lrc', '[00:01.00]第一句\n[00:05.00]第二句\n[00:09.00]第三句');
    engine = FakeMediaPlayer();
  });

  /// 打开音乐页并扫好曲库。歌曲按标题排：c、退潮以后、晚风停靠
  Future<ProviderContainer> pumpLibrary(
    WidgetTester tester, {
    bool animations = false,
  }) async {
    tester.view.physicalSize =
        const Size(1280, 900) * tester.view.devicePixelRatio;
    addTearDown(tester.view.resetPhysicalSize);
    // 正在放的那首有跳动的音量柱：关掉动画，不然 pumpAndSettle 停不下来
    if (!animations) {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
    }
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

  testWidgets('手机：点一首就放，整个列表成了队列；播放条出现，点开是正在播放页', (tester) async {
    final container = await pumpLibrary(tester);
    expect(find.byType(MusicPlayerBar), findsOneWidget);
    expect(inBar('c'), findsNothing); // 没放过歌：播放条不显示

    await tester.tap(find.text('c'));
    await settleIo(tester);
    expect(engine.calls, contains('open $c'));
    expect(inBar('c'), findsOneWidget);
    final player = container.read(musicPlayerProvider);
    expect([for (final e in player.queue.sequence) e.item.path], [c, b, a]);

    // 点播放条 → 正在播放页；下一首、暂停
    await tester.tap(inBar('c'));
    await tester.pumpAndSettle();
    expect(find.byType(NowPlayingPage), findsOneWidget);
    // 设置里的「用封面颜色做背景」默认开（测试里的封面不是真图片，取不出颜色，用深灰底）
    await tester.tap(
      find.descendant(
        of: find.byType(NowPlayingPage),
        matching: find.bySemanticsLabel('下一首'),
      ),
    );
    await settleIo(tester);
    expect(engine.openedPath, b);
    await tester.tap(
      find.descendant(
        of: find.byType(NowPlayingPage),
        matching: find.bySemanticsLabel('暂停'),
      ),
    );
    await tester.pumpAndSettle();
    expect(engine.isPlaying, isFalse);
    expect(
      find.descendant(
        of: find.byType(NowPlayingPage),
        matching: find.text('退潮以后'),
      ),
      findsOneWidget,
    );

    // 往下拖：收起
    await tester.drag(find.byType(NowPlayingPage), const Offset(0, 500));
    await tester.pumpAndSettle();
    expect(find.byType(NowPlayingPage), findsNothing);
    expect(inBar('退潮以后'), findsOneWidget);

    // 轻轻拖一点：弹回去，不收起
    await tester.tap(inBar('退潮以后'));
    await tester.pumpAndSettle();
    await tester.timedDrag(
      find.byType(NowPlayingPage),
      const Offset(0, 60),
      const Duration(milliseconds: 600),
    );
    await tester.pumpAndSettle();
    expect(find.byType(NowPlayingPage), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('收起'));
    await tester.pumpAndSettle();
    expect(find.byType(NowPlayingPage), findsNothing);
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
        of: find.byType(NowPlayingPage),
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

    // 点播放条左边的歌名 → 正在播放页（盖住内容区，侧栏还在）；Esc 收起
    await tester.tap(inBar('c'));
    await tester.pumpAndSettle();
    expect(find.byType(NowPlayingPage), findsOneWidget);
    expect(find.byType(Sidebar), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(NowPlayingPage), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('手机：正在播放页从下面滑上来，封面从播放条飞到大图；往下拖跟手收起', (tester) async {
    final container = await pumpLibrary(tester, animations: true);
    final player = container.read(musicPlayerProvider);
    final rows = [
      for (final t in container.read(libraryIndexProvider).value!.tracks) t.row,
    ];
    // 开始放再暂停（播放时音量柱一直在跳，pumpAndSettle 停不下来，所以这里不等动画停）。
    // 真的读写文件要放行一下真实时间
    Future<void> letIoRun() async {
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
    }

    unawaited(player.playList(rows));
    await letIoRun();
    expect(player.state.value.playing, isTrue);
    unawaited(player.pause());
    await letIoRun();
    await tester.pumpAndSettle();

    Finder covers() => find.descendant(
      of: find.byType(NowPlayingPage),
      matching: find.byType(TrackCover),
    );
    final rowsTitle = rows.first.title;
    await tester.tap(inBar(rowsTitle));
    await tester.pump();
    await tester.pump(AppMotion.page ~/ 3);
    await tester.pump();
    final route = NowPlayingRoute.of(
      tester.element(find.byType(NowPlayingPage)),
    )!;
    expect(route.progress, inExclusiveRange(0, 1));
    expect(covers(), findsNWidgets(2)); // 大封面藏着，飞的那张在路上
    await tester.pump(AppMotion.page);
    await tester.pump(AppMotion.page);
    expect(tester.binding.hasScheduledFrame, isFalse, reason: '还有动画在跑');
    expect(route.progress, 1);
    expect(covers(), findsOneWidget);

    // 拖到一半：页面跟着手指
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(NowPlayingPage)),
    );
    await gesture.moveBy(const Offset(0, 20));
    await gesture.moveBy(const Offset(0, 200));
    await tester.pump();
    expect(route.progress, inExclusiveRange(0.5, 1));
    await gesture.moveBy(const Offset(0, 300));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.byType(NowPlayingPage), findsNothing);
  });

  /// 歌词这一行现在的不透明度（当前行 1，其他行变淡）
  double lineOpacity(WidgetTester tester, String text) => tester
      .widget<AnimatedOpacity>(
        find
            .ancestor(
              of: find.text(text),
              matching: find.byType(AnimatedOpacity),
            )
            .first,
      )
      .opacity;

  testWidgets('手机：「歌词」按钮切到歌词；当前行跟着播放高亮；点一行跳过去', (tester) async {
    await pumpLibrary(tester);
    await tester.tap(find.text('晚风停靠'));
    await settleIo(tester);
    await tester.tap(inBar('晚风停靠'));
    await settleIo(tester);
    expect(find.text('第一句'), findsNothing); // 先显示封面

    await tester.tap(find.bySemanticsLabel('歌词'));
    await settleIo(tester);
    expect(find.text('第一句'), findsOneWidget);

    engine.emitPosition(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(lineOpacity(tester, '第二句'), 1);
    expect(lineOpacity(tester, '第一句'), lessThan(1));

    await tester.tap(find.text('第三句'));
    await tester.pumpAndSettle();
    expect(engine.calls, contains('seek 0:00:09.000000'));
    expect(lineOpacity(tester, '第三句'), 1);

    // 左右滑切回封面
    await tester.fling(find.byType(NowPlayingPage), const Offset(400, 0), 1500);
    await settleIo(tester);
    expect(find.text('第一句'), findsNothing);
  });

  testWidgets('电脑宽窗口：歌词一直在右边；没有歌词时说明怎么加', (tester) async {
    await pumpLibrary(tester);
    await tester.tap(find.text('c'));
    await tester.pump(kDoubleTapMinTime);
    await tester.tap(find.text('c'));
    await settleIo(tester);
    await tester.tap(inBar('c'));
    await settleIo(tester);
    expect(find.text('没有找到歌词'), findsOneWidget);
    expect(find.bySemanticsLabel('歌词'), findsNothing); // 不用切换按钮

    await tester.tap(find.bySemanticsLabel('下一首'));
    await settleIo(tester);
    await tester.tap(find.bySemanticsLabel('下一首'));
    await settleIo(tester);
    expect(find.text('第一句'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
}
