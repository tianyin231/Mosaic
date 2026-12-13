import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/app.dart';
import 'package:mosaic/app/commands/command_palette.dart';
import 'package:mosaic/app/router.dart';
import 'package:mosaic/app/shell/toolbar_search.dart';
import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/core/platform/shortcuts.dart';
import 'package:mosaic/design/components/key_hint.dart';
import 'package:mosaic/design/components/pressable.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/appearance.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/modules/home/home_module.dart';
import 'package:mosaic/modules/home/ui/pages/home_page.dart';
import 'package:mosaic/modules/settings/settings_module.dart';
import 'package:mosaic/modules/settings/ui/pages/settings_page.dart';

import '../../helpers/app_harness.dart';
import '../../helpers/fake_module.dart';

void main() {
  Future<ProviderContainer> pumpApp(
    WidgetTester tester, {
    List<AppModule> extra = const [],
    Size size = const Size(1280, 800),
  }) async {
    tester.view.physicalSize = size * tester.view.devicePixelRatio;
    addTearDown(tester.view.resetPhysicalSize);
    final c = ProviderContainer(
      overrides: testAppOverrides(
        modules: [
          const HomeModule(),
          FakeModule('music'),
          ...extra,
          const SettingsModule(),
        ],
      ),
    );
    addTearDown(c.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: c, child: const MosaicApp()),
    );
    await tester.pumpAndSettle();
    return c;
  }

  Future<void> pressCtrl(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(key);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
  }

  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(
      find.descendant(
        of: find.byType(CommandPalette),
        matching: find.byType(EditableText),
      ),
      text,
    );
    await tester.pumpAndSettle();
  }

  testWidgets('Ctrl+K 打开，Esc 关闭；开着时再按不会开第二个', (tester) async {
    await pumpApp(tester);
    await pressCtrl(tester, LogicalKeyboardKey.keyK);
    expect(find.byType(CommandPalette), findsOneWidget);
    await pressCtrl(tester, LogicalKeyboardKey.keyK);
    expect(find.byType(CommandPalette), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(CommandPalette), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('点工具栏的搜索框打开；输入过滤，回车执行第一条', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byType(ToolbarSearch));
    await tester.pumpAndSettle();
    expect(find.text('打开设置'), findsOneWidget);

    await type(tester, '设置');
    expect(find.text('打开假模块 music'), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.byType(CommandPalette), findsNothing);
    expect(find.byType(SettingsPage), findsOneWidget);
  });

  testWidgets('用关键词也能搜到；方向键选择', (tester) async {
    await pumpApp(tester);
    await pressCtrl(tester, LogicalKeyboardKey.keyK);
    await type(tester, 'music');
    expect(find.text('打开假模块 music'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown); // 只有一条，转回第一条
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('music 的页面'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('没有结果时说明', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byType(ToolbarSearch));
    await tester.pumpAndSettle();
    await type(tester, '不存在的东西');
    expect(find.text('没有找到「不存在的东西」'), findsOneWidget);
  });

  testWidgets('Ctrl+, 直接打开设置', (tester) async {
    await pumpApp(tester);
    await pressCtrl(tester, LogicalKeyboardKey.comma);
    expect(find.byType(SettingsPage), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('「切换到深色模式」', (tester) async {
    final c = await pumpApp(tester);
    await tester.tap(find.byType(ToolbarSearch));
    await tester.pumpAndSettle();
    await type(tester, '深色');
    await tester.tap(find.text('切换到深色模式'));
    await tester.pumpAndSettle();
    expect(c.read(appearanceProvider).themeMode, ThemeMode.dark);
  });

  testWidgets('模块的命令出现在面板里，点了执行', (tester) async {
    var ran = 0;
    await pumpApp(
      tester,
      extra: [
        FakeModule(
          'files',
          moduleCommands: [
            AppCommand(
              id: 'refresh',
              title: '刷新文件列表',
              icon: AppIcons.arrowClockwise,
              run: (_) => ran++,
            ),
          ],
        ),
      ],
    );
    await tester.tap(find.byType(ToolbarSearch));
    await tester.pumpAndSettle();
    await type(tester, '刷新');
    await tester.tap(find.text('刷新文件列表'));
    await tester.pumpAndSettle();
    expect(ran, 1);
  });

  testWidgets('搜模块内容：先初始化模块，结果按模块分组；改了搜索词旧结果作废', (tester) async {
    final files = FakeModule(
      'files',
      searchFor: (q) async => [
        SearchResult(
          title: '$q 的报告.pdf',
          icon: AppIcons.filePdf,
          open: (context) {},
        ),
      ],
    );
    await pumpApp(tester, extra: [files]);
    await tester.tap(find.byType(ToolbarSearch));
    await tester.pumpAndSettle();
    expect(files.searchedQueries, isEmpty); // 没输入时不搜

    await type(tester, '年终');
    expect(files.initCount, 1);
    expect(files.searchedQueries, ['年终']);
    expect(
      find.descendant(
        of: find.byType(CommandPalette),
        matching: find.text('假模块 files'),
      ),
      findsOneWidget,
    ); // 分组标题
    expect(find.text('年终 的报告.pdf'), findsOneWidget);

    await type(tester, '月度');
    expect(find.text('年终 的报告.pdf'), findsNothing);
    expect(find.text('月度 的报告.pdf'), findsOneWidget);
  });

  testWidgets('手机上：首页右上角的搜索按钮打开', (tester) async {
    await pumpApp(tester, size: const Size(390, 844));
    expect(find.byType(ToolbarSearch), findsNothing);
    await tester.tap(find.bySemanticsLabel('搜索'));
    await tester.pumpAndSettle();
    expect(find.byType(CommandPalette), findsOneWidget);
  });

  testWidgets('手机上：首页往下拉打开搜索', (tester) async {
    await pumpApp(tester, size: const Size(390, 844));
    await tester.drag(find.byType(HomePage), const Offset(0, 300));
    await tester.pumpAndSettle();
    expect(find.byType(CommandPalette), findsOneWidget);
  });

  testWidgets('手机档不显示快捷键', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byType(ToolbarSearch));
    await tester.pumpAndSettle();
    expect(find.text('Ctrl ,'), findsNothing); // 测试环境默认是安卓（手机档）
  });

  testWidgets('电脑档显示快捷键', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byType(ToolbarSearch));
    await tester.pumpAndSettle();
    expect(find.text('Ctrl ,'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  group('命令的快捷键', () {
    late int ran;
    late bool allowed;

    Future<void> pumpWithSpace(WidgetTester tester) async {
      ran = 0;
      allowed = true;
      await pumpApp(
        tester,
        extra: [
          FakeModule(
            'files',
            moduleCommands: [
              AppCommand(
                id: 'toggle',
                title: '空格命令',
                icon: AppIcons.play,
                shortcut: const SingleActivator(LogicalKeyboardKey.space),
                shortcutInTextField: false,
                shortcutEnabled: (_) => allowed,
                run: (_) => ran++,
              ),
            ],
          ),
        ],
      );
    }

    testWidgets('能用时直接执行', (tester) async {
      await pumpWithSpace(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(ran, 1);
    });

    testWidgets('命令说现在不生效时不执行', (tester) async {
      await pumpWithSpace(tester);
      allowed = false;
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(ran, 0);
    });

    testWidgets('焦点在输入框里时让给输入框', (tester) async {
      await pumpWithSpace(tester);
      await pressCtrl(tester, LogicalKeyboardKey.keyK);
      expect(find.byType(CommandPalette), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(ran, 0);
    });
  });

  group('搜索结果的附加操作（P6-8）', () {
    late List<String> ran;

    setUp(() => ran = []);

    SearchResult result(String name, {bool code = true}) => SearchResult(
      title: name,
      subtitle: 'me@example.com',
      icon: AppIcons.key,
      open: (_) => ran.add('打开 $name'),
      actions: [
        SearchAction(
          title: '复制密码',
          icon: AppIcons.password,
          shortcut: AppShortcuts.primary(LogicalKeyboardKey.keyC),
          run: (_) => ran.add('密码 $name'),
        ),
        if (code)
          SearchAction(
            title: '复制验证码',
            icon: AppIcons.lockKey,
            shortcut: AppShortcuts.primary(
              LogicalKeyboardKey.keyC,
              shift: true,
            ),
            run: (_) => ran.add('验证码 $name'),
          ),
      ],
    );

    Future<void> pumpVault(WidgetTester tester, {Size? size}) => pumpApp(
      tester,
      size: size ?? const Size(1280, 800),
      extra: [
        FakeModule(
          'files',
          searchFor: (q) async => [
            result('GitHub'),
            result('GitLab', code: false),
          ],
        ),
      ],
    );

    Future<void> ctrlShift(WidgetTester tester, LogicalKeyboardKey key) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(key);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
    }

    testWidgets('电脑：选中的那一行才有按钮；快捷键做选中那一行的；底下写着快捷键', (tester) async {
      await pumpVault(tester);
      await pressCtrl(tester, LogicalKeyboardKey.keyK);
      await type(tester, 'git');
      // 第一行选中：只有它有按钮，提示里带快捷键
      expect(find.bySemanticsLabel('复制密码（Ctrl C）'), findsOneWidget);
      expect(find.bySemanticsLabel('复制验证码（Ctrl Shift C）'), findsOneWidget);
      expect(
        find.text('Enter 打开  ·  Ctrl C 复制密码  ·  Ctrl Shift C 复制验证码'),
        findsOneWidget,
      );

      await ctrlShift(tester, LogicalKeyboardKey.keyC);
      expect(ran, ['验证码 GitHub']);
      expect(find.byType(CommandPalette), findsNothing); // 先关面板

      // 换到第二行：它没有验证码，Ctrl+Shift+C 什么都不做
      await pressCtrl(tester, LogicalKeyboardKey.keyK);
      await type(tester, 'git');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('复制密码（Ctrl C）'), findsOneWidget);
      expect(find.text('Enter 打开  ·  Ctrl C 复制密码'), findsOneWidget);
      await ctrlShift(tester, LogicalKeyboardKey.keyC);
      expect(ran, ['验证码 GitHub']);
      expect(find.byType(CommandPalette), findsOneWidget);
      await pressCtrl(tester, LogicalKeyboardKey.keyC);
      expect(ran, ['验证码 GitHub', '密码 GitLab']);

      // 点按钮：做这个操作，不是打开
      await pressCtrl(tester, LogicalKeyboardKey.keyK);
      await type(tester, 'git');
      await tester.tap(find.bySemanticsLabel('复制密码（Ctrl C）'));
      await tester.pumpAndSettle();
      expect(ran.last, '密码 GitHub');
      expect(ran, isNot(contains('打开 GitHub')));
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

    testWidgets('搜索框里选中了文字：Ctrl+C 留给输入框（复制选中的字）', (tester) async {
      await pumpVault(tester);
      await pressCtrl(tester, LogicalKeyboardKey.keyK);
      await type(tester, 'git');
      final field = find.descendant(
        of: find.byType(CommandPalette),
        matching: find.byType(EditableText),
      );
      tester.widget<EditableText>(field).controller.selection =
          const TextSelection(baseOffset: 0, extentOffset: 3);
      await tester.pump();
      // 只是选中了文字：结果还在，不重新搜（不会闪一下「搜索中」）
      expect(find.textContaining('搜索中'), findsNothing);
      expect(find.bySemanticsLabel('复制密码（Ctrl C）'), findsOneWidget);
      await pressCtrl(tester, LogicalKeyboardKey.keyC);
      expect(ran, isEmpty);
      expect(find.byType(CommandPalette), findsOneWidget);
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

    testWidgets('手机：每行都有按钮（不写快捷键），点了就做', (tester) async {
      await pumpVault(tester, size: const Size(390, 844));
      await tester.tap(find.bySemanticsLabel('搜索'));
      await tester.pumpAndSettle();
      await type(tester, 'git');
      expect(find.bySemanticsLabel('复制密码'), findsNWidgets(2));
      expect(find.bySemanticsLabel('复制验证码'), findsOneWidget);
      expect(find.textContaining('Enter 打开'), findsNothing);
      await tester.tap(find.bySemanticsLabel('复制密码').last);
      await tester.pumpAndSettle();
      expect(ran, ['密码 GitLab']);
    });
  });
  group('样子（UI-8）', () {
    final desktop = TargetPlatformVariant.only(TargetPlatform.windows);

    /// 面板里现在选中（亮着）的行
    List<String?> selectedRows(WidgetTester tester) => [
      for (final p in tester.widgetList<Pressable>(
        find.descendant(
          of: find.byType(CommandPalette),
          matching: find.byType(Pressable),
        ),
      ))
        if (p.selected ?? false) p.semanticLabel,
    ];

    Future<void> pumpWithResults(WidgetTester tester, {Size? size}) => pumpApp(
      tester,
      size: size ?? const Size(1280, 800),
      extra: [
        FakeModule(
          'files',
          searchFor: (q) async => [
            SearchResult(
              title: 'GitHub',
              subtitle: 'me@example.com',
              icon: AppIcons.key,
              open: (_) {},
            ),
          ],
        ),
      ],
    );

    testWidgets('电脑：快捷键是靠右的小方块；一打开就选中第一行', (tester) async {
      await pumpApp(tester);
      await pressCtrl(tester, LogicalKeyboardKey.keyK);
      final hint = find.ancestor(
        of: find.text('Ctrl ,'),
        matching: find.byType(KeyHint),
      );
      expect(hint, findsOneWidget);
      final row = find
          .ancestor(of: hint, matching: find.byType(Pressable))
          .first;
      // 行的右边只隔着行的内边距
      expect(
        tester.getTopRight(row).dx - tester.getTopRight(hint).dx,
        AppSpacing.sm,
      );
      expect(selectedRows(tester), ['打开首页']);
    }, variant: desktop);

    testWidgets('灰字紧跟在标题后面，不是从行中间开始', (tester) async {
      await pumpWithResults(tester);
      await pressCtrl(tester, LogicalKeyboardKey.keyK);
      await type(tester, 'git');
      final title = find.descendant(
        of: find.byType(CommandPalette),
        matching: find.text('GitHub'),
      );
      final subtitle = find.text('me@example.com');
      // 按字实际多宽量（文字框可能被撑得比字宽）
      final titleWidth = tester
          .renderObject<RenderParagraph>(
            find.descendant(of: title, matching: find.byType(RichText)),
          )
          .getMaxIntrinsicWidth(double.infinity);
      expect(
        tester.getTopLeft(subtitle).dx - tester.getTopLeft(title).dx,
        closeTo(titleWidth + AppSpacing.sm, 1),
      );
      // 字的底线对齐（标题、灰字字号不一样）
      expect(
        tester.getBottomLeft(subtitle).dy,
        closeTo(tester.getBottomLeft(title).dy, 3),
      );
    }, variant: desktop);

    testWidgets('标题短时灰字用完后面的地方；都长时灰字至少留 45%', (tester) async {
      const longTitle = '一个名字特别特别长的条目一直写到这一行放不下为止还要再长一点点';
      // 测试字体里每个字一样宽（字号那么宽）：14 个字比这一块的 45% 宽、比剩下的窄
      const subtitle = 'me@example.com';
      const longSubtitle = 'someone.with.a.long.address@example.com';
      await pumpApp(
        tester,
        size: const Size(390, 844),
        extra: [
          FakeModule(
            'files',
            searchFor: (q) async => [
              for (final (title, sub) in [
                ('短', subtitle),
                (longTitle, longSubtitle),
              ])
                SearchResult(
                  title: title,
                  subtitle: sub,
                  icon: AppIcons.key,
                  open: (_) {},
                ),
            ],
          ),
        ],
      );
      await tester.tap(find.bySemanticsLabel('搜索'));
      await tester.pumpAndSettle();
      await type(tester, 'x');
      RenderParagraph paragraph(Finder text) =>
          tester.renderObject<RenderParagraph>(
            find.descendant(of: text, matching: find.byType(RichText)),
          );
      // 标题短：灰字完整显示（以前限死 45%，后面空着也被截成「…」）
      expect(paragraph(find.text(subtitle)).didExceedMaxLines, isFalse);
      // 都长：标题被截，灰字至少留这一块的 45%
      final title = find.descendant(
        of: find.byType(CommandPalette),
        matching: find.text(longTitle),
      );
      expect(paragraph(title).didExceedMaxLines, isTrue);
      final row = tester.getSize(
        find.ancestor(of: title, matching: find.byType(Expanded)).first,
      );
      expect(
        tester.getSize(find.text(longSubtitle)).width,
        greaterThanOrEqualTo(row.width * 0.45 - 1),
      );
    });

    testWidgets('手机：打开时不选中哪一行；接了键盘按方向键才选', (tester) async {
      await pumpApp(tester, size: const Size(390, 844));
      await tester.tap(find.bySemanticsLabel('搜索'));
      await tester.pumpAndSettle();
      expect(selectedRows(tester), isEmpty);
      // 打了字也不选
      await type(tester, '打开');
      expect(selectedRows(tester), isEmpty);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(selectedRows(tester), ['打开首页']);
    });

    testWidgets('手机：没选中时按回车（接了键盘）执行第一行', (tester) async {
      final c = await pumpApp(tester, size: const Size(390, 844));
      await tester.tap(find.bySemanticsLabel('搜索'));
      await tester.pumpAndSettle();
      await type(tester, '设置');
      expect(selectedRows(tester), isEmpty);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.byType(CommandPalette), findsNothing);
      expect(c.read(routerProvider).state.uri.path, '/settings');
    });
  });
}
