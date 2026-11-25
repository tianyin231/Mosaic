import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/app.dart';
import 'package:mosaic/app/commands/command_palette.dart';
import 'package:mosaic/app/shell/toolbar_search.dart';
import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/appearance.dart';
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
}
