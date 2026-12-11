import 'dart:io';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/app.dart';
import 'package:mosaic/app/router.dart';
import 'package:mosaic/core/platform/file_launcher.dart';
import 'package:mosaic/core/platform/file_places.dart';
import 'package:mosaic/core/platform/storage_access.dart';
import 'package:mosaic/design/components/settings_rows.dart';
import 'package:mosaic/design/components/page_header.dart';
import 'package:mosaic/design/components/pressable.dart';
import 'package:mosaic/design/components/text_field.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/modules/files/data/directory_lister.dart';
import 'package:mosaic/modules/files/files_module.dart';
import 'package:mosaic/modules/files/ui/controllers/files_prefs.dart';
import 'package:mosaic/modules/files/ui/controllers/folder_providers.dart';
import 'package:mosaic/modules/files/ui/pages/preview_page.dart';
import 'package:mosaic/modules/files/ui/pages/folder_page.dart';
import 'package:mosaic/modules/files/ui/widgets/file_rows.dart';
import 'package:mosaic/modules/files/ui/widgets/folder_header.dart';
import 'package:mosaic/modules/home/home_module.dart';
import 'package:mosaic/modules/settings/settings_module.dart';

import '../../../helpers/app_harness.dart';
import '../../../helpers/io_harness.dart';

class _Places implements FilePlacesService {
  _Places(this.root);

  final String root;

  @override
  String? get browseBase => null;

  @override
  Future<List<FilePlace>> folders() async => [
    FilePlace(PlaceKind.documents, '$root/文档'),
  ];

  @override
  Future<List<FilePlace>> roots() async => [FilePlace(PlaceKind.drive, root)];
}

class _Access implements StorageAccessService {
  _Access(this.current);

  StorageAccess current;
  int requests = 0;

  @override
  Future<StorageAccess> status() async => current;

  @override
  Future<StorageAccess> request() async {
    requests++;
    current = StorageAccess.granted;
    return current;
  }

  @override
  Future<bool> openSettings() async => true;
}

class _Launcher implements FileLauncher {
  final opened = <String>[];

  @override
  bool get supported => true;

  @override
  Future<bool> openDefault(String path) async {
    opened.add(path);
    return true;
  }

  @override
  Future<bool> reveal(String path) async => true;
}

/// 文件模块的浏览（P3-3）：位置 → 文件夹 → 预览页，排序、过滤、网格、键盘、收藏、最近、安卓权限。
void main() {
  late Directory tmp;
  late String docs;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('mosaic_files_ui_');
    addTearDown(() => tmp.deleteSync(recursive: true));
    docs = '${tmp.path}/文档';
    Directory('$docs/子文件夹').createSync(recursive: true);
    File('$docs/10.txt').writeAsStringSync('ten');
    File('$docs/2.txt').writeAsStringSync('two!!');
    File('$docs/.hidden').writeAsStringSync('');
    File('$docs/周报.md').writeAsStringSync('# 周报');
  });

  Future<ProviderContainer> pumpApp(
    WidgetTester tester, {
    StorageAccessService? access,
    FileLauncher? launcher,
    Size size = const Size(1280, 900),
  }) async {
    tester.view.physicalSize = size * tester.view.devicePixelRatio;
    addTearDown(tester.view.resetPhysicalSize);
    final container = ProviderContainer(
      overrides: [
        ...testAppOverrides(
          modules: [
            const HomeModule(),
            const FilesModule(),
            const SettingsModule(),
          ],
        ),
        filePlacesProvider.overrideWithValue(_Places(tmp.path)),
        storageAccessProvider.overrideWithValue(
          access ?? _Access(StorageAccess.granted),
        ),
        fileLauncherProvider.overrideWithValue(launcher ?? _Launcher()),
        // 在当前 isolate 里读（测试里开后台 isolate 很慢）
        directoryListerProvider.overrideWithValue(
          (p) async => listDirectorySync(p),
        ),
        filesNowProvider.overrideWithValue(() => 1000),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const MosaicApp()),
    );
    await settleIo(tester);
    container.read(routerProvider).go('/files');
    await settleIo(tester);
    return container;
  }

  List<String> rowNames(WidgetTester tester) => [
    for (final w in tester.widgetList<DesktopFileRow>(
      find.byType(DesktopFileRow),
    ))
      w.entry.name,
  ];

  testWidgets('位置 → 文件夹：文件夹在前、数字自然排序、隐藏文件不显示；点表头换排序', (tester) async {
    final container = await pumpApp(tester);
    expect(find.text('常用'), findsOneWidget);
    // 「位置」和设置页一样一组一张卡片（UI-2）
    expect(
      find.descendant(
        of: find.widgetWithText(SettingsGroup, '常用'),
        matching: find.widgetWithText(SettingsRow, '文档'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('文档'));
    await settleIo(tester);
    expect(find.byType(FolderPage), findsOneWidget);
    expect(rowNames(tester), ['子文件夹', '2.txt', '10.txt', '周报.md']);
    expect(find.text('· 4 项'), findsOneWidget);

    // 点「大小」：从大到小（文件夹仍然在前）
    await tester.tap(find.text('大小'));
    await tester.pumpAndSettle();
    expect(rowNames(tester), ['子文件夹', '周报.md', '2.txt', '10.txt']);
    expect(container.read(filesPrefsProvider).sort.descending, isTrue);

    // 打开「显示隐藏文件」
    await container.read(filesPrefsProvider.notifier).setShowHidden(true);
    await tester.pumpAndSettle();
    expect(rowNames(tester), contains('.hidden'));
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('电脑窗口拖到很窄：右边几列依次省掉，过滤框占满，不超出', (tester) async {
    // 电脑窗口最小 360 宽（用户报的 Dock 超出就是在这么窄的时候）
    await pumpApp(tester, size: const Size(360, 800));
    // 「位置」的小箭头还和名字在一行（窄了只挪放不下的宽控件）
    final docsRow = find.widgetWithText(SettingsRow, '文档');
    final caret = find.descendant(
      of: docsRow,
      matching: find.byIcon(AppIcons.caretRight),
    );
    expect(
      tester.getCenter(caret).dy,
      moreOrLessEquals(tester.getCenter(find.text('文档')).dy, epsilon: 1),
    );
    await tester.tap(find.text('文档'));
    await settleIo(tester);
    expect(tester.takeException(), isNull);
    expect(rowNames(tester), contains('周报.md'));
    // 名字放得下，只剩大小一列：表头没有「修改时间」「类型」
    expect(find.text('大小'), findsOneWidget);
    expect(find.text('修改时间'), findsNothing);
    expect(find.text('类型'), findsNothing);
    final name = tester.getSize(find.text('周报.md'));
    expect(name.width, greaterThan(0));
    // 窄：按钮在标题那一行，过滤框挪到下面单独一行、占满（右边和按钮对齐）
    var filter = tester.getRect(find.byType(AppTextField));
    var star = tester.getRect(find.bySemanticsLabel('收藏这个文件夹'));
    expect(filter.top, greaterThan(star.bottom));
    expect(
      filter.right,
      moreOrLessEquals(
        tester.getRect(find.bySemanticsLabel('网格')).right,
        epsilon: 1,
      ),
    );
    // 打了字再拖宽，过滤框搬到标题那一行，字还在
    await tester.enterText(find.byType(EditableText), 'zb');
    await tester.pumpAndSettle();

    // 拖宽：几列都回来，过滤框回到最宽 260、在标题那一行
    tester.view.physicalSize =
        const Size(1280, 900) * tester.view.devicePixelRatio;
    await tester.pumpAndSettle();
    expect(rowNames(tester), ['周报.md']);
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      'zb',
    );
    await tester.enterText(find.byType(EditableText), '');
    await tester.pumpAndSettle();
    expect(find.text('修改时间'), findsOneWidget);
    expect(find.text('类型'), findsOneWidget);
    filter = tester.getRect(find.byType(AppTextField));
    star = tester.getRect(find.bySemanticsLabel('收藏这个文件夹'));
    expect(
      filter.width,
      moreOrLessEquals(FileBrowserSizes.filterWidth, epsilon: 0.01),
    );
    expect(filter.center.dy, moreOrLessEquals(star.center.dy, epsilon: 1));
    expect(filter.right, lessThan(star.left));
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('过滤（可以用拼音）和网格视图', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('文档'));
    await settleIo(tester);
    await tester.enterText(find.byType(EditableText), 'zb');
    await tester.pumpAndSettle();
    expect(rowNames(tester), ['周报.md']);
    await tester.enterText(find.byType(EditableText), '没有');
    await tester.pumpAndSettle();
    expect(find.text('没有名字里含「没有」的项目'), findsOneWidget);
    await tester.enterText(find.byType(EditableText), '');
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('网格'));
    await tester.pumpAndSettle();
    expect(find.byType(FileGridTile), findsNWidgets(4));
    expect(find.byType(DesktopFileRow), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('面包屑在标题下面、和标题的字对齐，后面是几项；点面包屑换文件夹，过滤框清空（UI-6）', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('文档'));
    await settleIo(tester);
    final crumbs = find.descendant(
      of: find.byType(Breadcrumbs),
      matching: find.byType(Pressable),
    );
    final title = find.descendant(
      of: find.byType(AppPageHeader),
      matching: find.text('文档'),
    );
    expect(tester.getRect(crumbs.first).left, tester.getRect(title).left);
    expect(
      tester.getRect(crumbs.first).top,
      greaterThan(tester.getRect(title).bottom),
    );
    expect(
      find.descendant(
        of: find.byType(Breadcrumbs),
        matching: find.text('· 4 项'),
      ),
      findsOneWidget,
    );
    expect(
      tester.getRect(crumbs.last).right,
      lessThan(tester.getRect(find.byType(Breadcrumbs)).right),
    );

    Finder crumb(String name) => find.descendant(
      of: find.byType(Breadcrumbs),
      matching: find.text(name),
    );
    // 从列表点进来是推入新的一页；在面包屑上点（换地址）才会用同一页，所以先点进子文件夹再点回来
    await tester.tap(find.text('子文件夹'));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settleIo(tester);
    await tester.tap(crumb('文档'));
    await settleIo(tester);
    await tester.enterText(find.byType(EditableText), 'zb');
    await tester.pumpAndSettle();
    expect(rowNames(tester), ['周报.md']);
    // 再点上一级（临时文件夹）：换了文件夹，过滤框里不该还留着「zb」
    await tester.tap(crumb(tmp.path.split('/').last));
    await settleIo(tester);
    expect(rowNames(tester), contains('文档'));
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      isEmpty,
    );
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('键盘：↓ 选中、回车打开；打开的文件进「最近」；Backspace 到上一级', (tester) async {
    final launcher = _Launcher();
    final container = await pumpApp(tester, launcher: launcher);
    await tester.tap(find.text('文档'));
    await settleIo(tester);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown); // 子文件夹
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown); // 2.txt
    await tester.pump();
    final selected = tester
        .widgetList<DesktopFileRow>(find.byType(DesktopFileRow))
        .where((r) => r.selected)
        .single;
    expect(selected.entry.name, '2.txt');

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settleIo(tester);
    expect(find.byType(PreviewPage), findsOneWidget);
    expect(find.text('two!!', findRichText: true), findsOneWidget);
    expect(
      container.read(filesPrefsProvider).recent.single.path,
      '$docs/2.txt',
    );

    await tester.tap(find.bySemanticsLabel('用默认应用打开'));
    await tester.pump();
    expect(launcher.opened, ['$docs/2.txt']);

    // 返回文件夹，Backspace 到上一级（临时文件夹）
    await tester.tap(find.bySemanticsLabel('返回'));
    await settleIo(tester);
    await tester.tap(find.text('子文件夹'));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await settleIo(tester);
    expect(rowNames(tester), contains('文档'));
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('收藏文件夹后出现在「位置」最上面；「最近」里找不到的文件点了会移除', (tester) async {
    final container = await pumpApp(tester);
    await tester.tap(find.text('文档'));
    await settleIo(tester);
    await tester.tap(find.bySemanticsLabel('收藏这个文件夹'));
    await tester.pump(const Duration(seconds: 3));
    expect(container.read(filesPrefsProvider).isFavorite(docs), isTrue);

    await tester.tap(find.bySemanticsLabel('返回'));
    await settleIo(tester);
    expect(find.text('收藏'), findsOneWidget);

    // 最近：一个还在、一个已经删掉了
    final prefs = container.read(filesPrefsProvider.notifier);
    await prefs.recordOpened('$docs/没了.txt');
    await prefs.recordOpened('$docs/2.txt');
    container.read(routerProvider).go('/files/recent');
    await settleIo(tester);
    expect(find.text('找不到文件'), findsOneWidget);
    await tester.tap(find.text('没了.txt'));
    await tester.pump();
    expect(container.read(filesPrefsProvider).recent.map((r) => r.path), [
      '$docs/2.txt',
    ]);
    await tester.pump(const Duration(seconds: 3));
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('手机上「最近」和文件夹里的行一样，右边「⋯」能从最近中移除（UI-6）', (tester) async {
    final container = await pumpApp(tester, size: const Size(390, 844));
    final prefs = container.read(filesPrefsProvider.notifier);
    await prefs.recordOpened('$docs/10.txt');
    await prefs.recordOpened('$docs/2.txt');
    container.read(routerProvider).go('/files/recent');
    await settleIo(tester);
    expect(find.byType(MobileFileRow), findsNWidgets(2));
    await tester.tap(
      find.descendant(
        of: find.widgetWithText(MobileFileRow, '2.txt'),
        matching: find.bySemanticsLabel('更多'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('从最近中移除'));
    await tester.pumpAndSettle();
    expect(container.read(filesPrefsProvider).recent.map((r) => r.path), [
      '$docs/10.txt',
    ]);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('没有存储权限时先说明，打开后显示位置', (tester) async {
    final access = _Access(StorageAccess.denied);
    await pumpApp(tester, access: access, size: const Size(400, 800));
    expect(find.text('需要「所有文件访问权限」'), findsOneWidget);
    expect(find.text('文档'), findsNothing);
    await tester.tap(find.text('去打开权限'));
    await settleIo(tester);
    expect(access.requests, 1);
    expect(find.text('文档'), findsOneWidget);
    // 手机上「位置」也是名字和小箭头在一行（UI-3 前一版窄了就叠起来，手机上全叠了）
    expect(
      tester
          .getCenter(
            find.descendant(
              of: find.widgetWithText(SettingsRow, '文档'),
              matching: find.byIcon(AppIcons.caretRight),
            ),
          )
          .dy,
      moreOrLessEquals(tester.getCenter(find.text('文档')).dy, epsilon: 1),
    );
    // 手机上点一下就打开文件夹
    await tester.tap(find.text('文档'));
    await settleIo(tester);
    expect(find.byType(MobileFileRow), findsNWidgets(4));
  });
}
