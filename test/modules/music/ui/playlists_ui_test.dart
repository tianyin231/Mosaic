import 'dart:io';

import 'package:flutter/gestures.dart' show kSecondaryButton;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/app.dart';
import 'package:mosaic/app/router.dart';
import 'package:mosaic/core/platform/audio_access.dart';
import 'package:mosaic/core/services/media/media_player.dart';
import 'package:mosaic/core/services/media/media_session.dart';
import 'package:mosaic/design/components/segmented_control.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/modules/home/home_module.dart';
import 'package:mosaic/modules/music/data/playlist_store.dart';
import 'package:mosaic/modules/music/music_module.dart';
import 'package:mosaic/modules/music/ui/controllers/browse_providers.dart';
import 'package:mosaic/modules/music/ui/controllers/music_providers.dart';
import 'package:mosaic/modules/music/ui/controllers/player_providers.dart';
import 'package:mosaic/modules/music/ui/controllers/playlist_providers.dart';
import 'package:mosaic/modules/music/ui/pages/now_playing_page.dart';
import 'package:mosaic/modules/music/ui/widgets/player_bar.dart';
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

/// 收藏和歌单的界面（P2-12）。
void main() {
  late Directory music;
  late FakeMediaPlayer engine;

  setUp(() {
    final tmp = Directory.systemTemp.createTempSync('mosaic_lists_');
    addTearDown(() => tmp.deleteSync(recursive: true));
    music = Directory('${tmp.path}/音乐');
    writeTrack(music, 'a.mp3', '晚风停靠|林间信号|海岸线|232000|1');
    writeTrack(music, '专辑/b.flac', '退潮以后|林间信号|海岸线|251000|1');
    writeTrack(music, 'c.mp3', '|||');
    engine = FakeMediaPlayer();
  });

  /// 打开音乐页、扫好曲库（歌按标题排：c、退潮以后、晚风停靠）。
  /// [phone]：手机大小；否则是 1280×900 的电脑窗口
  Future<ProviderContainer> pumpLibrary(
    WidgetTester tester, {
    bool phone = false,
  }) async {
    tester.view.physicalSize =
        (phone ? const Size(400, 860) : const Size(1280, 900)) *
        tester.view.devicePixelRatio;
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

  Future<void> go(WidgetTester tester, ProviderContainer c, String path) async {
    c.read(routerProvider).go(path);
    await settleIo(tester);
  }

  Future<void> rightClick(WidgetTester tester, String text) async {
    await tester.tapAt(
      tester.getCenter(find.text(text).first),
      buttons: kSecondaryButton,
    );
    await tester.pumpAndSettle();
  }

  /// 等轻提示消失
  Future<void> waitToast(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  }

  /// 按提示文字找按钮（AppTooltip 不进读屏，find.byTooltip 找不到）
  Finder tip(String message) =>
      find.byWidgetPredicate((w) => w is Tooltip && w.message == message);

  List<String> favorites(ProviderContainer c) =>
      c.read(favoritesProvider).value ?? const [];

  List<PlaylistInfo> playlists(ProviderContainer c) =>
      c.read(playlistsProvider).value ?? const [];

  group('电脑', () {
    testWidgets('收藏：菜单里收藏、鼠标移上去的爱心取消；「我喜欢」里能看到', (tester) async {
      final c = await pumpLibrary(tester);

      await rightClick(tester, '晚风停靠');
      await tester.tap(find.text('收藏'));
      await settleIo(tester);
      expect(find.text('已收藏'), findsOneWidget);
      expect(favorites(c), hasLength(1));
      await waitToast(tester);
      // 收藏了的歌这一行一直显示实心爱心
      expect(find.byIcon(AppIcons.heartFill), findsOneWidget);

      await go(tester, c, '/music/playlists');
      expect(find.text('我喜欢'), findsWidgets);
      expect(find.text('1 首'), findsOneWidget);
      await tester.tap(find.text('我喜欢').last);
      await settleIo(tester);
      expect(
        c.read(routerProvider).state.uri.path,
        '/music/playlists/favorites',
      );
      expect(find.text('晚风停靠'), findsOneWidget);
      expect(find.text('退潮以后'), findsNothing);

      // 点实心爱心取消收藏，列表空了
      await tester.tap(find.byIcon(AppIcons.heartFill).last);
      await settleIo(tester);
      expect(favorites(c), isEmpty);
      expect(find.textContaining('还没有收藏的歌'), findsOneWidget);
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

    testWidgets('新建歌单、加歌（重复的不加）、播放、改名、删除', (tester) async {
      final c = await pumpLibrary(tester);

      // 歌单视图最后一格「新建歌单」：名字预先填好并全选，直接打字就替换
      await go(tester, c, '/music/playlists');
      expect(find.text('0 个歌单'), findsOneWidget);
      await tester.tap(find.text('新建歌单'));
      await tester.pumpAndSettle();
      // 最上面那个输入框（下面还有页面上的搜索框）
      final field = find.byType(EditableText).last;
      expect(tester.widget<EditableText>(field).controller.text, '新歌单');
      await tester.enterText(field, '  ');
      await tester.pump();
      // 名字是空的不能创建
      await tester.tap(find.text('创建'));
      await tester.pumpAndSettle();
      expect(find.text('创建'), findsOneWidget);
      await tester.enterText(field, '跑步');
      await tester.pump();
      await tester.tap(find.text('创建'));
      await settleIo(tester);
      expect(find.text('已创建「跑步」'), findsOneWidget);
      await waitToast(tester);
      expect(find.text('跑步'), findsOneWidget);
      expect(find.text('1 个歌单'), findsOneWidget);

      // 歌曲的右键菜单「加到歌单…」
      await go(tester, c, '/music/songs');
      for (final title in ['晚风停靠', '退潮以后', '晚风停靠']) {
        await rightClick(tester, title);
        await tester.tap(find.text('加到歌单…'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('跑步'));
        await settleIo(tester);
        await waitToast(tester);
      }
      expect(playlists(c).single.items, hasLength(2));

      // 打开歌单：按加进去的顺序；播放
      await go(tester, c, '/music/playlists');
      await tester.tap(find.text('跑步'));
      await settleIo(tester);
      expect(find.text('2 首 · 8 分钟'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('晚风停靠')).dy,
        lessThan(tester.getTopLeft(find.text('退潮以后')).dy),
      );
      await tester.tap(find.text('播放'));
      await settleIo(tester);
      final player = c.read(musicPlayerProvider);
      expect(player.state.value.track?.title, '晚风停靠');
      expect(player.queue.sequence.length, 2);

      // 改名
      await tester.tap(tip('更多').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('重命名'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(EditableText).last, '慢跑');
      await tester.tap(find.text('保存'));
      await settleIo(tester);
      expect(find.text('慢跑'), findsOneWidget);

      // 删除：先问一下，删了回到歌单视图
      await tester.tap(tip('更多').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('删除歌单'));
      await tester.pumpAndSettle();
      expect(find.text('删除「慢跑」？'), findsOneWidget);
      await tester.tap(find.text('删除'));
      await settleIo(tester);
      expect(c.read(routerProvider).state.uri.path, '/music/playlists');
      expect(playlists(c), isEmpty);
      expect(find.text('慢跑'), findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

    testWidgets('拖手柄排序；右键「从歌单中移除」；找不到的歌显示成灰色', (tester) async {
      final c = await pumpLibrary(tester);
      final store = c.read(playlistStoreProvider);
      final index = c.read(libraryIndexProvider).value!;
      String key(String title) =>
          index.tracks.firstWhere((t) => t.row.title == title).row.trackKey;
      late String id;
      await tester.runAsync(() async {
        id = await store.createPlaylist(
          '一',
          trackKeys: [key('晚风停靠'), key('退潮以后'), '没了的歌|某人|某专辑|200'],
        );
      });
      await go(tester, c, '/music/playlists/$id');
      expect(find.text('找不到文件'), findsOneWidget);
      expect(find.text('没了的歌'), findsOneWidget);
      expect(find.text('3:20'), findsOneWidget);

      // 第一首往下拖到第二首后面
      final handle = find.byIcon(AppIcons.dotsSixVertical).first;
      final row =
          tester.getCenter(find.text('退潮以后')).dy -
          tester.getCenter(find.text('晚风停靠')).dy;
      final gesture = await tester.startGesture(tester.getCenter(handle));
      await tester.pump(const Duration(milliseconds: 100));
      await gesture.moveBy(Offset(0, row * 0.6));
      await tester.pump(const Duration(milliseconds: 100));
      await gesture.moveBy(Offset(0, row * 0.7));
      await tester.pump(const Duration(milliseconds: 100));
      await gesture.up();
      await settleIo(tester);
      expect(
        [for (final e in playlists(c).single.items) e.trackKey],
        [key('退潮以后'), key('晚风停靠'), '没了的歌|某人|某专辑|200'],
      );

      // 播放时跳过找不到的歌
      await tester.tap(find.text('播放'));
      await settleIo(tester);
      expect(c.read(musicPlayerProvider).queue.sequence.length, 2);

      await rightClick(tester, '晚风停靠');
      await tester.tap(find.text('从歌单中移除'));
      await settleIo(tester);
      expect(playlists(c).single.items, hasLength(2));
      expect(find.text('晚风停靠'), findsNothing);

      // 找不到的歌：点 × 移出
      await tester.tap(tip('从歌单中移除'));
      await settleIo(tester);
      expect(find.text('找不到文件'), findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

    testWidgets('正在播放页的爱心；命令「收藏正在放的歌」', (tester) async {
      final c = await pumpLibrary(tester);
      await tester.tap(find.text('播放全部'));
      await settleIo(tester);
      final track = c.read(musicPlayerProvider).state.value.track!;

      // 点播放条上的歌名打开正在播放页，点歌名旁边的爱心
      await tester.tap(
        find.descendant(
          of: find.byType(MusicPlayerBar),
          matching: find.text(track.title),
        ),
      );
      await settleIo(tester);
      expect(find.byType(NowPlayingPage), findsOneWidget);
      await tester.tap(
        find.descendant(of: find.byType(NowPlayingPage), matching: tip('收藏')),
      );
      await settleIo(tester);
      expect(favorites(c), [track.trackKey]);
      expect(
        find.descendant(of: find.byType(NowPlayingPage), matching: tip('取消收藏')),
        findsOneWidget,
      );
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
  });

  testWidgets('手机：分段控件里有「歌单」；歌单页里长按是拖动，不弹菜单', (tester) async {
    final c = await pumpLibrary(tester, phone: true);
    await tester.tap(
      find.descendant(
        of: find.byType(SegmentedControl<MusicView>),
        matching: find.text('歌单'),
      ),
    );
    await settleIo(tester);
    expect(c.read(routerProvider).state.uri.path, '/music/playlists');
    expect(find.text('我喜欢'), findsOneWidget);
    expect(find.text('新建歌单'), findsOneWidget);

    final store = c.read(playlistStoreProvider);
    final index = c.read(libraryIndexProvider).value!;
    late String id;
    await tester.runAsync(() async {
      id = await store.createPlaylist(
        '一',
        trackKeys: [for (final t in index.tracks) t.row.trackKey],
      );
    });
    await go(tester, c, '/music/playlists/$id');
    await tester.longPress(find.text('晚风停靠'));
    await tester.pumpAndSettle();
    expect(find.text('加到歌单…'), findsNothing);
    // 「⋯」还是能打开菜单
    await tester.tap(tip('更多').last);
    await tester.pumpAndSettle();
    expect(find.text('从歌单中移除'), findsOneWidget);
  });
}
