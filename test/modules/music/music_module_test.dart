import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/app.dart';
import 'package:mosaic/app/router.dart';
import 'package:mosaic/app/shell/side_nav.dart';
import 'package:mosaic/core/platform/audio_access.dart';
import 'package:mosaic/design/tokens/motion.dart';
import 'package:mosaic/modules/home/home_module.dart';
import 'package:mosaic/modules/music/music_module.dart';
import 'package:mosaic/modules/music/ui/controllers/music_providers.dart';
import 'package:mosaic/modules/music/ui/pages/browse_page.dart';
import 'package:mosaic/modules/music/ui/widgets/song_list.dart';
import 'package:mosaic/modules/music/ui/widgets/song_row.dart';
import 'package:mosaic/modules/settings/settings_module.dart';

import '../../helpers/app_harness.dart';
import '../../helpers/io_harness.dart';
import 'music_test_helpers.dart';

class FakeAccess implements AudioAccessService {
  FakeAccess(this.result);

  AudioAccess result;
  int opened = 0;

  @override
  Future<AudioAccess> request() async => result;

  @override
  Future<bool> openSettings() async {
    opened++;
    return true;
  }
}

void main() {
  late Directory tmp;
  late Directory music;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('mosaic_music_');
    addTearDown(() => tmp.deleteSync(recursive: true));
    music = Directory('${tmp.path}/音乐');
    writeTrack(music, 'a.mp3', '晚风停靠|林间信号|海岸线|232000|1');
    writeTrack(music, '专辑/b.flac', '退潮以后|林间信号|海岸线|251000|1');
    writeTrack(music, 'c.mp3', '|||');
  });

  Future<ProviderContainer> pumpMusic(
    WidgetTester tester, {
    AudioAccess access = AudioAccess.granted,
    FakeAccess? fakeAccess,
    String location = '/music',
    Size size = const Size(1280, 900),
  }) async {
    tester.view.physicalSize = size * tester.view.devicePixelRatio;
    addTearDown(tester.view.resetPhysicalSize);
    final c = ProviderContainer(
      overrides: [
        ...testAppOverrides(
          modules: [
            const HomeModule(),
            MusicModule(openDatabase: (_) => memoryDb(), scanRunner: scanHere),
            const SettingsModule(),
          ],
        ),
        audioAccessProvider.overrideWithValue(fakeAccess ?? FakeAccess(access)),
        pickMusicFolderProvider.overrideWithValue(
          (_) async => Uri.directory(music.path),
        ),
      ],
    );
    addTearDown(c.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: c, child: const MosaicApp()),
    );
    await tester.pumpAndSettle();
    c.read(routerProvider).go(location);
    await settleIo(tester);
    return c;
  }

  Future<void> addLibrary(WidgetTester tester) async {
    await tester.tap(find.text('添加音乐文件夹'));
    await settleIo(tester, rounds: 20);
    await tester.pump(const Duration(seconds: 3)); // 让轻提示消失
  }

  testWidgets('空曲库 → 添加文件夹 → 扫描 → 显示歌曲（手机样式）', (tester) async {
    await pumpMusic(tester);
    expect(find.text('还没有音乐'), findsOneWidget);
    await addLibrary(tester);

    expect(find.text('3 首 · 8 分钟'), findsOneWidget);
    expect(find.text('晚风停靠'), findsOneWidget);
    expect(find.text('退潮以后'), findsOneWidget);
    expect(find.text('林间信号 · 海岸线'), findsNWidgets(2));
    // 没有标签：标题用文件名，艺人专辑显示「未知」
    expect(find.text('c'), findsOneWidget);
    expect(find.text('未知艺人 · 未知专辑'), findsOneWidget);
  });

  testWidgets('电脑：表格显示时长；侧栏的子项切换视图；打开专辑和艺人', (tester) async {
    final c = await pumpMusic(tester);
    await addLibrary(tester);
    expect(find.text('3:52'), findsOneWidget);
    expect(find.text('--:--'), findsOneWidget);

    // 侧栏「音乐」下面的子项
    Finder inSidebar(String text) =>
        find.descendant(of: find.byType(Sidebar), matching: find.text(text));
    for (final label in ['歌曲', '专辑', '艺人', '文件夹']) {
      expect(inSidebar(label), findsOneWidget);
    }
    await tester.tap(inSidebar('专辑'));
    await settleIo(tester);
    expect(c.read(routerProvider).state.uri.path, '/music/albums');
    expect(find.text('2 张专辑'), findsOneWidget);
    expect(find.text('海岸线'), findsOneWidget);
    expect(find.text('未知专辑'), findsOneWidget);

    await tester.tap(find.text('海岸线'));
    await settleIo(tester);
    expect(find.text('2 首 · 8 分钟'), findsOneWidget);
    expect(find.text('晚风停靠'), findsOneWidget);
    expect(find.text('c'), findsNothing);
    // 两首都是专辑艺人：表格里不再每行写一遍；都没有曲号时按顺序写 1、2（UI-5）
    expect(
      find.descendant(
        of: find.byType(SongTableHeader),
        matching: find.text('艺人'),
      ),
      findsNothing,
    );
    expect(find.text('林间信号'), findsOneWidget); // 只有头部那个
    for (final n in ['1', '2']) {
      expect(
        find.descendant(
          of: find.byType(DesktopSongRow),
          matching: find.text(n),
        ),
        findsOneWidget,
      );
    }

    // 头部的艺人名可以点（表格里的艺人列也有这几个字）
    await tester.tap(find.text('林间信号').first);
    await settleIo(tester);
    expect(find.text('1 张专辑 · 2 首'), findsOneWidget);
    // 返回：回到专辑页
    await tester.tap(find.bySemanticsLabel('返回'));
    await settleIo(tester);
    expect(find.text('2 首 · 8 分钟'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('电脑窗口拖到很窄：歌曲表不分列，艺人和专辑写在歌名下面', (tester) async {
    await pumpMusic(tester, size: const Size(360, 800));
    await addLibrary(tester);
    expect(tester.takeException(), isNull);
    expect(find.byType(DesktopSongRow), findsWidgets);
    expect(find.text('林间信号 · 海岸线'), findsNWidgets(2));
    // 歌名没被挤成一两个字
    expect(tester.getSize(find.text('晚风停靠')).width, greaterThan(40));
    Finder inHeader(String text) => find.descendant(
      of: find.byType(SongTableHeader),
      matching: find.text(text),
    );
    expect(inHeader('标题'), findsOneWidget);
    expect(inHeader('时长'), findsOneWidget);
    expect(inHeader('艺人'), findsNothing);
    expect(inHeader('专辑'), findsNothing);

    // 拖宽：又分成几列
    tester.view.physicalSize =
        const Size(1280, 900) * tester.view.devicePixelRatio;
    await tester.pumpAndSettle();
    expect(inHeader('艺人'), findsOneWidget);
    expect(find.text('林间信号 · 海岸线'), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('从专辑网格推入专辑页时，网格页往左让开、淡出（不会两层叠在一起）', (tester) async {
    final c = await pumpMusic(tester);
    await addLibrary(tester);
    c.read(routerProvider).go('/music/albums');
    await settleIo(tester);

    await tester.tap(find.text('海岸线'));
    await tester.pump();
    await tester.pump(AppMotion.page ~/ 2);
    final grid = find.byType(MusicBrowsePage, skipOffstage: false);
    // 页面外面套着好几层动画（自己进来的、被盖住时让开的），只要有一层在往左移、在变淡就对了
    final slides = find
        .ancestor(of: grid, matching: find.byType(SlideTransition))
        .evaluate()
        .map((e) => (e.widget as SlideTransition).position.value.dx);
    expect(slides.any((dx) => dx < 0), isTrue);
    final fades = find
        .ancestor(of: grid, matching: find.byType(FadeTransition))
        .evaluate()
        .map((e) => (e.widget as FadeTransition).opacity.value);
    expect(fades.any((o) => o < 1), isTrue);
    await settleIo(tester);
  });

  testWidgets('搜索：可以用拼音首字母；切换视图后搜索词还在', (tester) async {
    final c = await pumpMusic(tester);
    await addLibrary(tester);
    await tester.enterText(find.byType(EditableText), 'wftk');
    await settleIo(tester);
    expect(find.text('晚风停靠'), findsOneWidget);
    expect(find.text('退潮以后'), findsNothing);

    await tester.enterText(find.byType(EditableText), '没有这首');
    await settleIo(tester);
    expect(find.text('没有找到「没有这首」'), findsOneWidget);

    await tester.enterText(find.byType(EditableText), 'haian');
    await settleIo(tester);
    c.read(routerProvider).go('/music/albums');
    await settleIo(tester);
    expect(find.text('haian'), findsOneWidget);
    expect(find.text('海岸线'), findsOneWidget);
    expect(find.text('未知专辑'), findsNothing);
  });

  testWidgets('搜索框的提示照各视图能搜的东西写（UI-5）', (tester) async {
    final c = await pumpMusic(tester);
    await addLibrary(tester);
    for (final (path, hint) in const [
      ('/music/songs', '搜索歌曲、艺人、专辑'),
      ('/music/albums', '搜索专辑、艺人'),
      ('/music/artists', '搜索艺人'),
      ('/music/playlists', '搜索歌单'),
    ]) {
      c.read(routerProvider).go(path);
      await settleIo(tester);
      expect(find.text(hint), findsOneWidget, reason: path);
    }
  });

  testWidgets(
    '系统字体调大：专辑、艺人格子放得下名字，不溢出（UI-1）',
    (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final c = await pumpMusic(tester);
      await addLibrary(tester);
      for (final path in ['/music/albums', '/music/artists']) {
        c.read(routerProvider).go(path);
        await settleIo(tester);
        expect(tester.takeException(), isNull, reason: path);
      }
      expect(find.text('林间信号'), findsOneWidget);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.windows,
    }),
  );

  testWidgets('文件夹：曲库文件夹 → 子文件夹和歌', (tester) async {
    final c = await pumpMusic(tester);
    await addLibrary(tester);
    c.read(routerProvider).go('/music/folders');
    await settleIo(tester);
    // 标题是文件夹名，路径写在几首后面（UI-5）
    expect(find.text('3 首 · ${music.path}'), findsOneWidget);
    expect(find.text(music.path), findsNothing);

    await tester.tap(find.text('3 首 · ${music.path}'));
    await settleIo(tester);
    expect(find.text('音乐'), findsWidgets); // 标题是文件夹名
    expect(find.text('专辑'), findsWidgets); // 子文件夹
    expect(find.text('晚风停靠'), findsOneWidget);
    expect(find.text('退潮以后'), findsNothing); // 在子文件夹里

    await tester.tap(find.text('1 首'));
    await settleIo(tester);
    expect(find.text('退潮以后'), findsOneWidget);
  });

  testWidgets('没给权限：提示，不打开选择框', (tester) async {
    await pumpMusic(tester, access: AudioAccess.denied);
    await tester.tap(find.text('添加音乐文件夹'));
    await settleIo(tester);
    expect(find.text('没有权限，读取不了音乐文件'), findsOneWidget);
    expect(find.text('还没有音乐'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('选了「不再询问」：说明原因，可以去系统设置', (tester) async {
    final access = FakeAccess(AudioAccess.permanentlyDenied);
    await pumpMusic(tester, fakeAccess: access);
    await tester.tap(find.text('添加音乐文件夹'));
    await tester.pumpAndSettle();
    expect(find.text('需要读取音乐的权限'), findsOneWidget);
    await tester.tap(find.text('去设置'));
    await tester.pumpAndSettle();
    expect(access.opened, 1);
    expect(find.text('需要读取音乐的权限'), findsNothing);
  });

  testWidgets('设置分区：列出文件夹、移除后歌也没了', (tester) async {
    final c = await pumpMusic(tester);
    await addLibrary(tester);

    c.read(routerProvider).go('/settings');
    await settleIo(tester);
    final folderRow = find.text(music.path, skipOffstage: false);
    await tester.ensureVisible(folderRow);
    await tester.pumpAndSettle();
    expect(folderRow, findsOneWidget);
    expect(find.textContaining('上次扫描'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('移除'));
    await settleIo(tester);
    expect(find.text('已移除（文件没有删除）'), findsOneWidget);
    expect(find.text('还没有添加文件夹'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));

    c.read(routerProvider).go('/music');
    await settleIo(tester);
    expect(find.text('还没有音乐'), findsOneWidget);
  });
}
