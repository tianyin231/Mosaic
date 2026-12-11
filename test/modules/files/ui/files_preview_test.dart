import 'dart:io';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart' show Size, TargetPlatform;
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/app/app.dart';
import 'package:mosaic/app/router.dart';
import 'package:mosaic/core/platform/file_places.dart';
import 'package:mosaic/modules/files/data/directory_lister.dart';
import 'package:mosaic/modules/files/files_module.dart';
import 'package:mosaic/modules/files/ui/controllers/folder_providers.dart';
import 'package:mosaic/modules/files/ui/files_routes.dart';
import 'package:mosaic/modules/files/ui/widgets/preview/file_info_view.dart';
import 'package:mosaic/modules/files/ui/widgets/preview/image_preview.dart';
import 'package:mosaic/modules/files/ui/widgets/preview/text_preview.dart';
import 'package:mosaic/modules/home/home_module.dart';

import '../../../helpers/app_harness.dart';
import '../../../helpers/images.dart';
import '../../../helpers/io_harness.dart';

class _Places implements FilePlacesService {
  @override
  String? get browseBase => null;
  @override
  Future<List<FilePlace>> folders() async => const [];
  @override
  Future<List<FilePlace>> roots() async => const [];
}

/// 预览页（P3-4）：按类型选预览方式。PDF 的渲染要原生的 PDFium，只在真机上看
void main() {
  late Directory dir;

  setUp(() {
    final tmp = Directory.systemTemp.createTempSync('mosaic_preview_');
    addTearDown(() => tmp.deleteSync(recursive: true));
    dir = Directory('${tmp.path}/资料')..createSync();
    File('${dir.path}/说明.md').writeAsStringSync('# 大标题\n\n正文**加粗**\n');
    File('${dir.path}/main.dart').writeAsStringSync('void main() {}\n');
    File('${dir.path}/data.bin').writeAsBytesSync([0, 1, 2, 3]);
    File('${dir.path}/noext').writeAsStringSync('纯文本');
  });

  Future<ProviderContainer> open(WidgetTester tester, String name) async {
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
    container.read(routerProvider).go(fileLocation('${dir.path}/$name'));
    // 读文本在后台 isolate 里，多放行几轮
    await settleIo(tester, rounds: 30);
    return container;
  }

  testWidgets('Markdown：渲染，切到源码', (tester) async {
    await open(tester, '说明.md');
    expect(find.byType(Markdown), findsOneWidget);
    expect(find.text('大标题', findRichText: true), findsOneWidget);
    await tester.tap(find.text('源码'));
    await settleIo(tester, rounds: 30);
    expect(find.byType(Markdown), findsNothing);
    expect(find.text('# 大标题', findRichText: true), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('代码：行号、语言、行数', (tester) async {
    await open(tester, 'main.dart');
    expect(find.byType(TextLines), findsOneWidget);
    expect(find.text('dart · 2 行'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('没有扩展名的文本当文本看，二进制显示文件信息', (tester) async {
    final c = await open(tester, 'noext');
    expect(find.text('纯文本', findRichText: true), findsOneWidget);
    c.read(routerProvider).go(fileLocation('${dir.path}/data.bin'));
    await settleIo(tester, rounds: 30);
    expect(find.byType(FileInfoView), findsOneWidget);
    expect(find.text('4 B'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('在预览页上换到另一个文件（命令面板、最近）：标题跟着换（UI-6）', (tester) async {
    final container = await open(tester, '说明.md');
    expect(find.text('说明.md'), findsOneWidget);
    container.read(routerProvider).go(fileLocation('${dir.path}/main.dart'));
    await settleIo(tester, rounds: 30);
    expect(find.text('main.dart'), findsOneWidget);
    expect(find.text('说明.md'), findsNothing);
    // 源码 / 预览的切换只在 Markdown 上有
    expect(find.text('源码'), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('图片：同一文件夹里左右切换，标题跟着变', (tester) async {
    final png = await tester.runAsync(() => makePng(8, 8));
    File('${dir.path}/a.png').writeAsBytesSync(png!);
    File('${dir.path}/b.png').writeAsBytesSync(png);
    await open(tester, 'a.png');
    expect(find.byType(ImagePreview), findsOneWidget);
    expect(find.text('1 / 2'), findsOneWidget);
    expect(find.text('a.png'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(find.text('2 / 2'), findsOneWidget);
    expect(find.text('b.png'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
}
