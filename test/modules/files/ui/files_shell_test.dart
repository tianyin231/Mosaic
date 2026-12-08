import 'dart:io';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/app.dart';
import 'package:mosaic/app/commands/command_palette.dart';
import 'package:mosaic/app/router.dart';
import 'package:mosaic/core/platform/file_places.dart';
import 'package:mosaic/modules/files/data/directory_lister.dart';
import 'package:mosaic/modules/files/domain/file_paths.dart';
import 'package:mosaic/modules/files/files_module.dart';
import 'package:mosaic/modules/files/ui/controllers/files_prefs.dart';
import 'package:mosaic/modules/files/ui/controllers/folder_providers.dart';
import 'package:mosaic/modules/files/ui/files_routes.dart';
import 'package:mosaic/modules/files/ui/pages/folder_page.dart';
import 'package:mosaic/modules/files/ui/pages/preview_page.dart';
import 'package:mosaic/modules/files/ui/widgets/recent_home_widget.dart';
import 'package:mosaic/modules/home/home_module.dart';

import '../../../helpers/app_harness.dart';
import '../../../helpers/io_harness.dart';

class _Places implements FilePlacesService {
  @override
  String? get browseBase => null;
  @override
  Future<List<FilePlace>> folders() async => const [];
  @override
  Future<List<FilePlace>> roots() async => const [];
}

/// 文件模块往外壳里放的东西（P3-6）：首页小组件「最近文件」、命令、命令面板搜索
void main() {
  late Directory dir;

  setUp(() {
    final tmp = Directory.systemTemp.createTempSync('mosaic_files_shell_');
    addTearDown(() => tmp.deleteSync(recursive: true));
    dir = Directory('${tmp.path}/工作')..createSync();
    File('${dir.path}/周报.txt').writeAsStringSync('本周完成');
  });

  Future<ProviderContainer> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize =
        const Size(1280, 900) * tester.view.devicePixelRatio;
    addTearDown(tester.view.resetPhysicalSize);
    final container = ProviderContainer(
      overrides: [
        ...testAppOverrides(modules: [const HomeModule(), const FilesModule()]),
        filePlacesProvider.overrideWithValue(_Places()),
        directoryListerProvider.overrideWithValue(
          (p) async => listDirectorySync(p),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const MosaicApp()),
    );
    await settleIo(tester);
    return container;
  }

  Future<void> palette(WidgetTester tester, String query) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(CommandPalette),
        matching: find.byType(EditableText),
      ),
      query,
    );
    // 停止输入 150 ms 后才搜
    await tester.pump(const Duration(milliseconds: 200));
    await settleIo(tester, rounds: 3);
  }

  testWidgets('首页「最近文件」：没有时给按钮；有了点一下打开预览', (tester) async {
    final c = await pumpApp(tester);
    expect(find.text('最近文件'), findsOneWidget);
    expect(find.text('还没有看过的文件'), findsOneWidget);

    await c
        .read(filesPrefsProvider.notifier)
        .recordOpened('${dir.path}/周报.txt');
    await tester.pumpAndSettle();
    // 每行：文件名 + 在哪个文件夹（UI-4）
    expect(
      find.descendant(
        of: find.byType(RecentFilesHomeWidget),
        matching: find.text(FilePaths.nameOf(dir.path)),
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('周报.txt'));
    await settleIo(tester, rounds: 30);
    expect(find.byType(PreviewPage), findsOneWidget);
    expect(find.text('本周完成', findRichText: true), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('命令面板：搜到最近的文件和收藏的文件夹', (tester) async {
    final c = await pumpApp(tester);
    final prefs = c.read(filesPrefsProvider.notifier);
    await prefs.recordOpened('${dir.path}/周报.txt');
    await prefs.addFavorite(dir.path);

    await palette(tester, 'zb');
    expect(
      find.descendant(
        of: find.byType(CommandPalette),
        matching: find.text('周报.txt'),
      ),
      findsOneWidget,
    );
    await palette(tester, 'gongzuo');
    expect(find.text('收藏的文件夹'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settleIo(tester);
    expect(find.byType(FolderPage), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('命令：收藏这个文件夹；不在文件夹页上时提示', (tester) async {
    final c = await pumpApp(tester);
    await palette(tester, '收藏 / 取消收藏这个文件夹');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(find.text('先打开一个文件夹'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));

    c.read(routerProvider).go(folderLocation(dir.path));
    await settleIo(tester);
    await palette(tester, '收藏 / 取消收藏这个文件夹');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settleIo(tester);
    expect(c.read(filesPrefsProvider).isFavorite(dir.path), isTrue);
    await tester.pump(const Duration(seconds: 3));
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
}
