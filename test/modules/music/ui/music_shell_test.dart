import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/app.dart';
import 'package:mosaic/app/commands/command_palette.dart';
import 'package:mosaic/app/router.dart';
import 'package:mosaic/app/shell/side_nav.dart';
import 'package:mosaic/core/module/module_providers.dart';
import 'package:mosaic/core/platform/audio_access.dart';
import 'package:mosaic/core/services/media/media_player.dart';
import 'package:mosaic/core/services/media/media_session.dart';
import 'package:mosaic/design/tokens/controls.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/modules/home/home_module.dart';
import 'package:mosaic/modules/music/music_module.dart';
import 'package:mosaic/modules/music/ui/controllers/music_providers.dart';
import 'package:mosaic/modules/music/ui/controllers/player_providers.dart';
import 'package:mosaic/modules/music/ui/pages/now_playing_page.dart';
import 'package:mosaic/modules/music/ui/widgets/now_playing_home_widget.dart';
import 'package:mosaic/modules/music/ui/widgets/player_controls.dart';
import 'package:mosaic/modules/music/ui/widgets/track_cover.dart';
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

/// 音乐模块往外壳里放的东西（P2-11）：命令和快捷键、首页小组件、搜索。
void main() {
  late Directory music;
  late FakeMediaPlayer engine;
  late String b, c;

  setUp(() {
    final tmp = Directory.systemTemp.createTempSync('mosaic_shell_');
    addTearDown(() => tmp.deleteSync(recursive: true));
    music = Directory('${tmp.path}/音乐');
    writeTrack(music, 'a.mp3', '晚风停靠|林间信号|海岸线|232000|1').path;
    b = writeTrack(music, '专辑/b.flac', '退潮以后|林间信号|海岸线|251000|1').path;
    c = writeTrack(music, 'c.mp3', '|||').path;
    engine = FakeMediaPlayer();
  });

  /// 电脑窗口（1280×900）。[addLibrary] 时打开音乐页、加好曲库（歌按标题排：c、退潮以后、晚风停靠）
  Future<ProviderContainer> pumpApp(
    WidgetTester tester, {
    bool addLibrary = true,
  }) async {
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
    await settleIo(tester);
    if (!addLibrary) return container;
    container.read(routerProvider).go('/music');
    await settleIo(tester);
    await tester.tap(find.text('添加音乐文件夹'));
    await settleIo(tester, rounds: 20);
    await tester.pump(const Duration(seconds: 3)); // 让轻提示消失
    return container;
  }

  Future<void> press(
    WidgetTester tester,
    LogicalKeyboardKey key, {
    bool ctrl = false,
  }) async {
    if (ctrl) await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(key);
    if (ctrl) await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await settleIo(tester, rounds: 3);
  }

  /// 打开命令面板，输入 [query]，执行第一条
  Future<void> runCommand(WidgetTester tester, String query) async {
    await press(tester, LogicalKeyboardKey.keyK, ctrl: true);
    await tester.enterText(
      find.descendant(
        of: find.byType(CommandPalette),
        matching: find.byType(EditableText),
      ),
      query,
    );
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settleIo(tester);
  }

  group('命令和快捷键', () {
    testWidgets('随机播放全部、打开正在播放（只盖住内容区）', (tester) async {
      final container = await pumpApp(tester);
      final player = container.read(musicPlayerProvider);

      await runCommand(tester, '随机播放全部');
      expect(player.state.value.shuffle, isTrue);
      expect(player.queue.sequence.length, 3);
      expect(engine.calls.where((x) => x.startsWith('open')), hasLength(1));

      // 在别的页面也能打开正在播放页，侧栏还在
      container.read(routerProvider).go('/home');
      await settleIo(tester);
      await runCommand(tester, '打开正在播放');
      expect(find.byType(NowPlayingPage), findsOneWidget);
      expect(find.byType(Sidebar), findsOneWidget);
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

    testWidgets('空格只在音乐页面上播放暂停，输入框里不算；Ctrl+→ / ← 切歌', (tester) async {
      final container = await pumpApp(tester);
      final player = container.read(musicPlayerProvider);
      await tester.tap(find.text('播放全部'));
      await settleIo(tester);
      expect(engine.openedPath, c);
      expect(player.state.value.playing, isTrue);

      await press(tester, LogicalKeyboardKey.space);
      expect(player.state.value.playing, isFalse);
      await press(tester, LogicalKeyboardKey.space);
      expect(player.state.value.playing, isTrue);

      // 在音乐页的搜索框里打字：空格和 Ctrl+→ 留给输入框
      await tester.tap(find.byType(EditableText).first);
      await tester.pump();
      await press(tester, LogicalKeyboardKey.space);
      await press(tester, LogicalKeyboardKey.arrowRight, ctrl: true);
      expect(player.state.value.playing, isTrue);
      expect(engine.openedPath, c);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();

      await press(tester, LogicalKeyboardKey.arrowRight, ctrl: true);
      expect(engine.openedPath, b);
      await press(tester, LogicalKeyboardKey.arrowLeft, ctrl: true);
      expect(engine.openedPath, c);

      // 别的页面上空格不管用，切歌的快捷键还能用
      container.read(routerProvider).go('/home');
      await settleIo(tester);
      await press(tester, LogicalKeyboardKey.space);
      expect(player.state.value.playing, isTrue);
      await press(tester, LogicalKeyboardKey.arrowRight, ctrl: true);
      expect(engine.openedPath, b);
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

    testWidgets('没用过音乐时：快捷键不初始化音乐模块；没在放时提示', (tester) async {
      final container = await pumpApp(tester, addLibrary: false);
      await press(tester, LogicalKeyboardKey.arrowRight, ctrl: true);
      expect(engine.calls, isEmpty);

      await runCommand(tester, '播放 / 暂停');
      // 轻提示 + 首页小组件里的说明
      expect(find.text('还没有在放的歌'), findsNWidgets(2));
      await tester.pump(const Duration(seconds: 3));

      // 曲库是空的：随机播放全部 → 提示并打开音乐页
      await runCommand(tester, '随机播放全部');
      expect(find.text('曲库里还没有歌，先添加音乐文件夹'), findsOneWidget);
      expect(
        container.read(routerProvider).state.uri.path,
        startsWith('/music'),
      );
      await tester.pump(const Duration(seconds: 3));
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
  });
  group('首页小组件「正在播放」', () {
    Finder inWidget(Finder f) =>
        find.descendant(of: find.byType(NowPlayingHomeWidget), matching: f);

    testWidgets('没放过歌：不初始化音乐；「随便听听」随机播放全部，然后显示歌和按钮', (tester) async {
      final container = await pumpApp(tester, addLibrary: false);
      expect(find.byType(NowPlayingHomeWidget), findsOneWidget);
      expect(container.read(moduleIsReadyProvider('music')), isFalse);

      // 曲库是空的：提示并打开音乐页，在那里加文件夹
      await tester.tap(inWidget(find.text('随便听听')));
      await settleIo(tester);
      expect(container.read(routerProvider).state.uri.path, '/music/songs');
      await tester.pump(const Duration(seconds: 3));
      await tester.tap(find.text('添加音乐文件夹'));
      await settleIo(tester, rounds: 20);
      await tester.pump(const Duration(seconds: 3));

      container.read(routerProvider).go('/home');
      await settleIo(tester);
      await tester.tap(inWidget(find.text('随便听听')));
      await settleIo(tester);
      final player = container.read(musicPlayerProvider);
      expect(player.state.value.shuffle, isTrue);
      final title = player.state.value.track!.title;
      expect(inWidget(find.text(title)), findsOneWidget);
      // 暂停、下一首
      await tester.tap(inWidget(find.bySemanticsLabel('暂停')));
      await settleIo(tester);
      expect(player.state.value.playing, isFalse);
      await tester.tap(inWidget(find.bySemanticsLabel('下一首')));
      await settleIo(tester);
      expect(player.state.value.track!.title, isNot(title));

      // 艺人 · 专辑；进度带时间、能拖（UI-4）。随机放的可能是没有标签的那首，换一首有专辑的
      final tagged = player.queue.sequence
          .map((e) => e.item)
          .firstWhere((t) => t.album != null);
      unawaited(player.playNow(tagged));
      await settleIo(tester);
      expect(
        inWidget(find.text('${tagged.artist} · ${tagged.album}')),
        findsOneWidget,
      );
      expect(inWidget(find.byType(ProgressBar)), findsOneWidget);

      // 格子宽：按钮和歌名在一行；格子窄（窗口拖窄、并排的窄格子）：大封面在上、按钮在下（UI-4）
      Future<Rect> nextButtonIn(double windowWidth) async {
        tester.view.physicalSize =
            Size(windowWidth, 900) * tester.view.devicePixelRatio;
        await settleIo(tester);
        return tester.getRect(inWidget(find.bySemanticsLabel('下一首')));
      }

      Rect cover() => tester.getRect(inWidget(find.byType(TrackCover)));
      // 560 宽：只有一列，格子比 420 宽
      expect((await nextButtonIn(560)).center.dy, lessThan(cover().bottom));
      expect(cover().height, CoverSizes.homeWidget);
      // 400 宽：格子比 420 窄
      expect((await nextButtonIn(400)).top, greaterThan(cover().bottom));
      expect(cover().height, CoverSizes.homeWidgetLarge);
      // 1280 宽：三列，「正在播放」是窄的、只占一列（UI-4 小组件墙），也是竖着排
      expect((await nextButtonIn(1280)).top, greaterThan(cover().bottom));
      expect(cover().height, CoverSizes.homeWidgetLarge);
      expect(
        tester.getSize(find.byType(NowPlayingHomeWidget)).width,
        lessThan(ControlSizes.homeWidgetRowWidth),
      );
      unawaited(player.pause());
      await settleIo(tester);

      // 点歌名打开正在播放页（只盖住内容区）
      await tester.tap(inWidget(find.text(player.state.value.track!.title)));
      await tester.pumpAndSettle();
      expect(find.byType(NowPlayingPage), findsOneWidget);
      expect(find.byType(Sidebar), findsOneWidget);
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
  });

  group('命令面板里搜音乐', () {
    Future<void> search(WidgetTester tester, String query) async {
      await press(tester, LogicalKeyboardKey.keyK, ctrl: true);
      await tester.enterText(
        find.descendant(
          of: find.byType(CommandPalette),
          matching: find.byType(EditableText),
        ),
        query,
      );
      await tester.pump(CommandPalette.searchDelay);
      await settleIo(tester);
    }

    Finder inPalette(String text) => find.descendant(
      of: find.byType(CommandPalette),
      matching: find.text(text),
    );

    testWidgets('搜歌名（可以用拼音），点了马上放，原来的队列还在', (tester) async {
      final container = await pumpApp(tester);
      await tester.tap(find.text('播放全部'));
      await settleIo(tester);
      final player = container.read(musicPlayerProvider);
      expect(engine.openedPath, c);

      await search(tester, 'wftk');
      expect(inPalette('晚风停靠'), findsOneWidget);
      await tester.tap(inPalette('晚风停靠'));
      await settleIo(tester);
      expect(player.state.value.track!.title, '晚风停靠');
      expect(player.queue.sequence.length, 4); // 插进去的，原来的 3 首还在
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

    testWidgets('搜专辑、艺人，点了打开它们的页面', (tester) async {
      final container = await pumpApp(tester);
      container.read(routerProvider).go('/home');
      await settleIo(tester);

      await search(tester, '海岸');
      expect(inPalette('专辑 · 林间信号'), findsOneWidget);
      await tester.tap(inPalette('海岸线'));
      await settleIo(tester);
      expect(
        container.read(routerProvider).state.uri.path,
        startsWith('/music/albums/'),
      );

      await search(tester, '林间');
      expect(inPalette('艺人 · 2 首'), findsOneWidget);
      await tester.tap(inPalette('林间信号').first);
      await settleIo(tester);
      expect(
        container.read(routerProvider).state.uri.path,
        startsWith('/music/artists/'),
      );
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
  });
}
