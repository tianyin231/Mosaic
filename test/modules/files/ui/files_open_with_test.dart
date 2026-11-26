import 'dart:io';

import 'package:flutter/gestures.dart' show kSecondaryButton;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/app.dart';
import 'package:mosaic/app/router.dart';
import 'package:mosaic/core/module/module_layout.dart';
import 'package:mosaic/core/platform/file_places.dart';
import 'package:mosaic/core/services/media/media_player.dart';
import 'package:mosaic/core/services/media/media_session.dart';
import 'package:mosaic/modules/files/data/directory_lister.dart';
import 'package:mosaic/modules/files/files_module.dart';
import 'package:mosaic/modules/files/ui/controllers/files_prefs.dart';
import 'package:mosaic/modules/files/ui/controllers/folder_providers.dart';
import 'package:mosaic/modules/files/ui/files_routes.dart';
import 'package:mosaic/modules/files/ui/pages/preview_page.dart';
import 'package:mosaic/modules/home/home_module.dart';
import 'package:mosaic/modules/music/music_module.dart';
import 'package:mosaic/modules/music/ui/controllers/player_providers.dart';

import '../../../helpers/app_harness.dart';
import '../../../helpers/fake_media.dart';
import '../../../helpers/io_harness.dart';
import '../../music/music_test_helpers.dart';

class _Places implements FilePlacesService {
  @override
  String? get browseBase => null;
  @override
  Future<List<FilePlace>> folders() async => const [];
  @override
  Future<List<FilePlace>> roots() async => const [];
}

/// 「用…打开」（P3-5）：文件里点音频交给音乐模块；菜单里能换成文件模块的预览；
/// 音乐模块关掉时音频也用预览打开。
void main() {
  late Directory dir;
  late FakeMediaPlayer engine;

  setUp(() {
    final tmp = Directory.systemTemp.createTempSync('mosaic_open_with_');
    addTearDown(() => tmp.deleteSync(recursive: true));
    dir = Directory('${tmp.path}/下载')..createSync();
    // 不是真的音频：读不出标签，标题用文件名
    File('${dir.path}/晚风.mp3').writeAsStringSync('not really audio');
    engine = FakeMediaPlayer();
  });

  Future<ProviderContainer> pumpFolder(WidgetTester tester) async {
    tester.view.physicalSize =
        const Size(1280, 900) * tester.view.devicePixelRatio;
    addTearDown(tester.view.resetPhysicalSize);
    final container = ProviderContainer(
      overrides: [
        ...testAppOverrides(
          modules: [
            const HomeModule(),
            MusicModule(openDatabase: (_) => memoryDb(), scanRunner: scanHere),
            const FilesModule(),
          ],
        ),
        filePlacesProvider.overrideWithValue(_Places()),
        directoryListerProvider.overrideWithValue(
          (p) async => listDirectorySync(p),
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
    container.read(routerProvider).go(folderLocation(dir.path));
    await settleIo(tester);
    return container;
  }

  Future<void> doubleClick(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.text(text));
    await settleIo(tester, rounds: 30);
  }

  testWidgets('双击音频：交给音乐模块马上放（不在曲库里也行），也记进「最近」', (tester) async {
    final c = await pumpFolder(tester);
    await doubleClick(tester, '晚风.mp3');
    expect(engine.openedPath, '${dir.path}/晚风.mp3');
    expect(c.read(musicPlayerProvider).state.value.track?.title, '晚风');
    expect(find.byType(PreviewPage), findsNothing);
    expect(c.read(filesPrefsProvider).recent.single.path, '${dir.path}/晚风.mp3');
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('右键菜单里有「在文件里预览」', (tester) async {
    await pumpFolder(tester);
    await tester.tap(find.text('晚风.mp3'), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('在文件里预览'));
    await settleIo(tester, rounds: 20);
    expect(find.byType(PreviewPage), findsOneWidget);
    expect(engine.openedPath, isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('音乐模块关掉时音频用预览打开', (tester) async {
    final c = await pumpFolder(tester);
    await c.read(moduleLayoutProvider.notifier).setEnabled('music', false);
    await settleIo(tester);
    await doubleClick(tester, '晚风.mp3');
    expect(find.byType(PreviewPage), findsOneWidget);
    expect(engine.openedPath, isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
}
