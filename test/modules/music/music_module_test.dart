import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/app.dart';
import 'package:mosaic/app/router.dart';
import 'package:mosaic/core/platform/audio_access.dart';
import 'package:mosaic/modules/home/home_module.dart';
import 'package:mosaic/modules/music/music_module.dart';
import 'package:mosaic/modules/music/ui/controllers/music_providers.dart';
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
  }) async {
    tester.view.physicalSize =
        const Size(1280, 900) * tester.view.devicePixelRatio;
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

  testWidgets('空曲库 → 添加文件夹 → 扫描 → 显示歌曲', (tester) async {
    await pumpMusic(tester);
    expect(find.text('还没有音乐'), findsOneWidget);

    await tester.tap(find.text('添加音乐文件夹'));
    await settleIo(tester, rounds: 20);

    expect(find.text('3 首歌'), findsOneWidget);
    expect(find.text('晚风停靠'), findsOneWidget);
    expect(find.text('退潮以后'), findsOneWidget);
    expect(find.text('林间信号 · 海岸线'), findsNWidgets(2));
    // 没有标签：标题用文件名，艺人专辑显示「未知」
    expect(find.text('c'), findsOneWidget);
    expect(find.text('未知艺人 · 未知专辑'), findsOneWidget);
    expect(find.text('3:52'), findsOneWidget);
    expect(find.text('--:--'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3)); // 让轻提示消失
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
    await tester.tap(find.text('添加音乐文件夹'));
    await settleIo(tester, rounds: 20);
    await tester.pump(const Duration(seconds: 3));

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
