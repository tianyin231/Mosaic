import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart'
    show LogicalKeyboardKey, SystemChannels, TextInputAction;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/app.dart';
import 'package:mosaic/app/commands/command_palette.dart';
import 'package:mosaic/app/plugins/installed_plugins.dart';
import 'package:mosaic/app/plugins/plugin_files.dart';
import 'package:mosaic/app/plugins/plugin_manifest.dart';
import 'package:mosaic/app/plugins/plugin_notifications.dart';
import 'package:mosaic/app/plugins/plugin_package.dart';
import 'package:mosaic/app/plugins/plugin_store.dart';
import 'package:mosaic/app/plugins/plugin_view.dart';
import 'package:mosaic/app/router.dart';
import 'package:mosaic/app/shell/side_nav.dart';
import 'package:mosaic/core/module/module_layout.dart';
import 'package:mosaic/core/module/module_registry.dart';
import 'package:mosaic/core/module/plugin_logs.dart';
import 'package:mosaic/core/platform/window/desktop_window.dart';
import 'package:mosaic/core/services/media/media_player.dart';
import 'package:mosaic/core/services/media/media_session.dart';
import 'package:mosaic/core/services/notifications/system_notifications.dart';
import 'package:mosaic/core/services/settings/key_value_store.dart';
import 'package:mosaic/core/services/settings/settings.dart';
import 'package:mosaic/design/components/progress.dart';
import 'package:mosaic/modules/home/home_module.dart';
import 'package:mosaic/modules/settings/ui/pages/plugin_logs_page.dart';
import 'package:mosaic/modules/settings/settings_module.dart';

import '../../helpers/app_harness.dart';
import '../../helpers/fake_desktop_window.dart';
import '../../helpers/fake_media.dart';
import '../../helpers/fake_module.dart';
import '../../helpers/images.dart';
import '../../helpers/io_harness.dart';
import '../../helpers/js_engine.dart';
import '../../helpers/notifications.dart';
import '../../helpers/plugins.dart';

/// 有输入框的原生页面：看装插件以后页面状态还在不在
class _TextModule extends FakeModule {
  _TextModule() : super('music');

  @override
  List<RouteBase> get routes => [
    GoRoute(
      path: '/music',
      builder: (_, _) => const Material(child: TextField()),
    ),
  ];
}

/// 计数器：页面、小组件、命令、存储都用上
PluginPackage _counter({
  String version = '0.1.0',
  String title = '计数',
  String id = 'counter',
}) => testPlugin(
  id,
  manifest: {
    'name': title,
    'version': version,
    'permissions': ['storage'],
    'homeWidget': {'title': '$title小组件'},
    'commands': [
      {'id': 'reset', 'title': '$title清零'},
    ],
  },
  ui:
      'import core; import mosaic;\n'
      'widget Page = PageFrame(title: "$title的页面", child: Column(children: [\n'
      '  Label(text: ["$id=", data.n]),\n'
      '  Button(label: "$id加一", onPressed: event "add" {}),\n'
      '  Button(label: "$id卡死", onPressed: event "loop" {}),\n'
      ']));\n'
      'widget HomeWidget = Label(text: ["小组件$id=", data.n]);',
  js:
      'let n = mosaic.storage.get("n") ?? 0;\n'
      'const show = () => { mosaic.storage.set("n", n); mosaic.setState({ n }); };\n'
      'mosaic.on("add", () => { n++; show(); });\n'
      'mosaic.on("loop", () => { while (true) {} });\n'
      'mosaic.onCommand("reset", () => { n = 0; show(); mosaic.toast("$title清零了"); });\n'
      'show();',
);

void main() {
  late _TextModule music;
  late MemoryKeyValueStore settings;

  setUp(() {
    music = _TextModule();
    settings = MemoryKeyValueStore();
  });

  Future<ProviderContainer> pumpApp(
    WidgetTester tester, {
    List<PluginPackage> installed = const [],
    List<Override> overrides = const [],
  }) async {
    tester.view.physicalSize =
        const Size(1280, 900) * tester.view.devicePixelRatio;
    addTearDown(tester.view.resetPhysicalSize);
    var plugins = const PluginLoad();
    if (installed.isNotEmpty) {
      final dir = Directory.systemTemp.createTempSync('mosaic_installed_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final store = PluginStore(dir);
      await tester.runAsync(() async {
        for (final p in installed) {
          await store.install(p);
        }
        plugins = await store.loadAll(pluginL10n);
      });
    }
    final c = ProviderContainer(
      overrides: [
        ...testAppOverrides(
          modules: [const HomeModule(), music, const SettingsModule()],
          store: settings,
          plugins: plugins,
        ),
        ...overrides,
      ],
    );
    addTearDown(c.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: c, child: const MosaicApp()),
    );
    await settleManyIo(tester);
    return c;
  }

  PluginInstaller installer(ProviderContainer c) =>
      c.read(pluginInstallerProvider);

  Future<void> install(
    WidgetTester tester,
    ProviderContainer c,
    PluginPackage p,
  ) async {
    unawaited(installer(c).install(p));
    await settleManyIo(tester);
  }

  Finder inSidebar(String text) =>
      find.descendant(of: find.byType(Sidebar), matching: find.text(text));

  Future<void> go(WidgetTester tester, ProviderContainer c, String path) async {
    c.read(routerProvider).go(path);
    await settleManyIo(tester);
  }

  String path(ProviderContainer c) =>
      c.read(routerProvider).routerDelegate.currentConfiguration.uri.path;

  final desktop = TargetPlatformVariant.only(TargetPlatform.windows);

  group('装好马上能用', () {
    testWidgets('侧栏、首页小组件、页面、命令都有；路由和原生模块不受影响', (tester) async {
      final c = await pumpApp(tester);
      final router = c.read(routerProvider);
      await go(tester, c, '/music');
      await tester.enterText(find.byType(EditableText).first, '没写完的字');
      expect(music.initCount, 1);

      await install(tester, c, _counter());
      expect(inSidebar('计数'), findsOneWidget);
      // 还在原来的页面上，写了一半的字还在，模块没有重来
      expect(find.text('没写完的字'), findsOneWidget);
      expect(c.read(routerProvider), same(router));
      expect((music.initCount, music.disposeCount), (1, 0));

      await tester.tap(inSidebar('计数'));
      await settleManyIo(tester);
      expect(path(c), '/counter');
      expect(find.text('counter=0'), findsOneWidget);
      await tester.tap(find.text('counter加一'));
      await tester.pumpAndSettle();
      expect(find.text('counter=1'), findsOneWidget);

      await go(tester, c, '/home');
      expect(find.text('小组件counter=1'), findsOneWidget);

      await go(tester, c, '/music');
      expect(find.text('没写完的字'), findsOneWidget);
    }, variant: desktop);

    testWidgets('命令面板里执行命令，弹轻提示', (tester) async {
      final c = await pumpApp(tester);
      await install(tester, c, _counter());
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(CommandPalette),
          matching: find.byType(EditableText),
        ),
        '计数清零',
      );
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('计数清零了'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
    }, variant: desktop);

    testWidgets('只有小组件、没有页面的（示例「每日一句」）：不在侧栏里，回首页就有', (tester) async {
      final c = await pumpApp(tester);
      await go(tester, c, '/settings');
      final quote = await tester.runAsync(
        () => PluginPackage.fromDirectory(
          Directory('assets/plugins/quote'),
          pluginL10n,
        ),
      );
      await install(tester, c, quote!);
      expect(inSidebar('每日一句'), findsNothing);
      await tester.tap(inSidebar('首页'));
      await settleManyIo(tester);
      expect(find.text('每日一句'), findsOneWidget);
      expect(find.text('换一句'), findsOneWidget);
    }, variant: desktop);

    testWidgets('启动时就装好的也一样', (tester) async {
      final c = await pumpApp(tester, installed: [_counter()]);
      expect(inSidebar('计数'), findsOneWidget);
      expect(find.text('小组件counter=0'), findsOneWidget);
      await go(tester, c, '/counter');
      expect(find.text('计数的页面'), findsOneWidget);
    }, variant: desktop);
  }, skip: skipWithoutJsEngine);

  testWidgets(
    '番茄钟（例子）：走起来、到点的通知排给系统、暂停、记住',
    (tester) async {
      final pomodoro = await tester.runAsync(
        () => PluginPackage.fromDirectory(
          Directory('docs/plugins/examples/pomodoro'),
          pluginL10n,
        ),
      );
      final system = FakeSystemNotifications();
      final c = await pumpApp(
        tester,
        installed: [pomodoro!],
        overrides: [systemNotificationsProvider.overrideWithValue(system)],
      );
      expect(find.text('25:00'), findsOneWidget);
      await go(tester, c, '/pomodoro');
      expect(find.text('25:00'), findsOneWidget);
      expect(find.byType(AppProgressRing), findsOneWidget);
      expect(find.text('今天完成'), findsOneWidget);
      await tester.tap(find.text('开始'));
      await tester.pumpAndSettle();
      // 脚本里看的是真的时间，定时器是测试的假时钟：两边都要走
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 1200)),
      );
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(find.text('25:00'), findsNothing);
      expect(find.text('24:59'), findsOneWidget);
      final (_, notification, at) = system.scheduled.single;
      expect(notification.title, '专注结束');
      expect(notification.source, '番茄钟');
      expect(
        at.difference(DateTime.now()).inSeconds,
        inInclusiveRange(24 * 60, 25 * 60),
      );
      await tester.tap(find.text('暂停'));
      await settleManyIo(tester);
      expect(system.scheduled, isEmpty);
      expect(settings.get('pomodoro.data.state'), contains('"mode":"focus"'));
      expect(find.text('插件出错了'), findsNothing);
    },
    variant: desktop,
    skip: skipWithoutJsEngine != null,
  );

  testWidgets(
    '提醒（例子）：10 秒后、取消',
    (tester) async {
      final example = await tester.runAsync(
        () => PluginPackage.fromDirectory(
          Directory('docs/plugins/examples/reminder'),
          pluginL10n,
        ),
      );
      final system = FakeSystemNotifications();
      final c = await pumpApp(
        tester,
        installed: [example!],
        overrides: [systemNotificationsProvider.overrideWithValue(system)],
      );
      await go(tester, c, '/reminder');
      expect(find.text('现在没有排着的提醒'), findsOneWidget);
      await tester.enterText(find.byType(EditableText), '喝水');
      await tester.tap(find.text('10 秒后'));
      await waitFor(tester, find.textContaining('提醒你'));
      final (_, notification, at) = system.scheduled.single;
      expect(notification.title, '喝水');
      expect(notification.source, '提醒');
      expect(at.difference(DateTime.now()).inSeconds, inInclusiveRange(5, 10));
      await tester.tap(find.text('取消'));
      await waitFor(tester, find.text('现在没有排着的提醒'));
      expect(system.scheduled, isEmpty);
      expect(find.text('插件出错了'), findsNothing);
    },
    variant: desktop,
    skip: skipWithoutJsEngine != null,
  );

  testWidgets(
    '插件模板：回车、按钮都能添加，打勾，首页数字，命令清掉做完的；console.log 进日志',
    (tester) async {
      final template = await tester.runAsync(
        () => PluginPackage.fromDirectory(
          Directory('docs/plugins/template'),
          pluginL10n,
        ),
      );
      final c = await pumpApp(tester, installed: [template!]);
      await go(tester, c, '/myplugin');
      expect(find.text('还没有，写一条试试'), findsOneWidget);
      await tester.enterText(find.byType(EditableText), '买菜');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(EditableText), '洗衣服');
      await tester.tap(find.text('添加'));
      await tester.pumpAndSettle();
      expect(find.text('共 2 条，点一下打勾'), findsOneWidget);
      await tester.tap(find.text('买菜'));
      await tester.pumpAndSettle();
      expect(settings.get('myplugin.data.items'), contains('"done":true'));

      await go(tester, c, '/home');
      expect(find.text('1'), findsOneWidget);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(CommandPalette),
          matching: find.byType(EditableText),
        ),
        '清掉做完的',
      );
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('清掉了 1 条'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      expect(settings.get('myplugin.data.items'), isNot(contains('买菜')));
      expect(
        [
          for (final e in c.read(pluginLogBookProvider).entries('myplugin'))
            e.message,
        ],
        ['添加了 买菜', '添加了 洗衣服'],
      );
      expect(find.text('插件出错了'), findsNothing);
    },
    variant: desktop,
    skip: skipWithoutJsEngine != null,
  );

  group('通知', () {
    PluginPackage reminder() => testPlugin(
      'reminder',
      manifest: {
        'api': 4,
        'name': '提醒',
        'permissions': ['notification'],
      },
    );

    testWidgets('点了通知：窗口拿到前面，打开那个插件；关掉了的不跳', (tester) async {
      final system = FakeSystemNotifications();
      final window = FakeDesktopWindow();
      final c = await pumpApp(
        tester,
        installed: [reminder()],
        overrides: [
          systemNotificationsProvider.overrideWithValue(system),
          desktopWindowProvider.overrideWithValue(window),
        ],
      );
      expect(path(c), '/home');
      system.tap(pluginNotificationPayload('reminder'));
      await settleManyIo(tester);
      expect(path(c), '/reminder');
      expect(find.text('插件的页面'), findsOneWidget);
      expect(window.calls, ['bringToFront']);

      await go(tester, c, '/home');
      await c.read(moduleLayoutProvider.notifier).setEnabled('reminder', false);
      await settleManyIo(tester);
      system
        ..tap(pluginNotificationPayload('reminder'))
        ..tap('不是插件的');
      await settleManyIo(tester);
      expect(path(c), '/home');
    }, variant: desktop);

    testWidgets('App 是点通知打开的：打开那个插件', (tester) async {
      final system = FakeSystemNotifications()
        ..launchPayload = pluginNotificationPayload('reminder');
      final c = await pumpApp(
        tester,
        installed: [reminder()],
        overrides: [systemNotificationsProvider.overrideWithValue(system)],
      );
      expect(path(c), '/reminder');
    }, variant: desktop);

    testWidgets('启动时：清掉已经卸载的插件留下的，留着的先准备好', (tester) async {
      final system = FakeSystemNotifications();
      final before = PluginNotifications(
        system: system,
        settings: SettingsService(settings).scope('shell'),
      );
      final at = DateTime.now().add(const Duration(hours: 1));
      for (final id in ['reminder', 'gone']) {
        await before.send(
          id,
          key: '',
          notification: SystemNotification(title: id),
          at: at,
        );
      }
      await pumpApp(
        tester,
        installed: [reminder()],
        overrides: [systemNotificationsProvider.overrideWithValue(system)],
      );
      expect([for (final s in system.scheduled) s.$2.title], ['reminder']);
      expect(system.prepared, isTrue);
    }, variant: desktop);
  });

  group('选文件的例子', () {
    Future<PluginPackage> example(WidgetTester tester, String name) async =>
        (await tester.runAsync(
          () => PluginPackage.fromDirectory(
            Directory('docs/plugins/examples/$name'),
            pluginL10n,
          ),
        ))!;

    testWidgets('相框：添加、首页显示、点一下换、删掉；手机上也能排下', (tester) async {
      final photo = (await tester.runAsync(() => makePng(600, 300)))!;
      final c = await pumpApp(
        tester,
        installed: [await example(tester, 'photos')],
        overrides: [
          pluginFilePickerProvider.overrideWithValue(
            ({required title, required kind, types = const []}) async =>
                PickedPluginFile(
                  name: '照片.png',
                  length: photo.length,
                  read: () async => photo,
                ),
          ),
        ],
      );
      expect(find.text('还没有照片，打开「相框」添加'), findsOneWidget);
      await go(tester, c, '/photos');
      expect(find.text('删掉选中的'), findsNothing);
      for (var n = 1; n <= 2; n++) {
        await tester.tap(find.text('添加照片'));
        await waitFor(tester, find.text('$n 张，点一张放到首页'));
      }
      expect(find.byType(Image), findsNWidgets(2));
      expect(find.text('在首页'), findsOneWidget);
      final first = settings.get('photos.data.current');

      await go(tester, c, '/home');
      expect(find.byType(Image), findsOneWidget);
      await tester.tap(find.byType(Image));
      await settleManyIo(tester);
      expect(settings.get('photos.data.current'), isNot(first));

      await go(tester, c, '/photos');
      tester.view.physicalSize =
          const Size(360, 640) * tester.view.devicePixelRatio;
      await settleManyIo(tester);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('删掉选中的'));
      await waitFor(tester, find.text('1 张，点一张放到首页'));
      expect(find.text('插件出错了'), findsNothing);
    }, variant: desktop);

    testWidgets('白噪音：添加声音就循环放、暂停、调音量、删掉', (tester) async {
      final players = <FakeMediaPlayer>[];
      final session = FakeMediaSession();
      final sound = List.filled(1000, 1);
      final c = await pumpApp(
        tester,
        installed: [await example(tester, 'noise')],
        overrides: [
          pluginFilePickerProvider.overrideWithValue(
            ({required title, required kind, types = const []}) async =>
                PickedPluginFile(
                  name: '雨声.mp3',
                  length: sound.length,
                  read: () async => Uint8List.fromList(sound),
                ),
          ),
          mediaPlayerFactoryProvider.overrideWithValue(() {
            final p = FakeMediaPlayer();
            players.add(p);
            return p;
          }),
          mediaSessionProvider.overrideWithValue(session),
        ],
      );
      expect(find.text('还没选声音'), findsOneWidget);
      await go(tester, c, '/noise');
      await tester.tap(find.text('添加声音…'));
      await waitFor(tester, find.text('正在放 · 音量 80%'));
      final p = players.single;
      expect(p.looping, isTrue);
      expect(p.volume, 0.8);
      expect(session.shown!.title, '雨声.mp3');
      expect(session.shown!.artist, '白噪音');
      expect(find.text('雨声.mp3'), findsWidgets);

      await tester.tap(find.text('暂停'));
      await waitFor(tester, find.text('暂停了 · 音量 80%'));
      await tester.tap(find.text('大声'));
      await waitFor(tester, find.text('暂停了 · 音量 90%'));
      expect(p.volume, closeTo(0.9, 1e-9));

      await tester.tap(find.text('删掉选中的'));
      await waitFor(tester, find.text('还没选声音'));
      expect(p.calls, contains('stop'));
      expect(find.text('插件出错了'), findsNothing);
    }, variant: desktop);

    testWidgets('字数统计：选文件、数、取消', (tester) async {
      PickedPluginFile? next;
      final c = await pumpApp(
        tester,
        installed: [await example(tester, 'wordcount')],
        overrides: [
          pluginFilePickerProvider.overrideWithValue(
            ({required title, required kind, types = const []}) async => next,
          ),
        ],
      );
      await go(tester, c, '/wordcount');
      await tester.tap(find.text('选一个文件'));
      await settleManyIo(tester);
      expect(find.text('还没选文件'), findsOneWidget);
      final text = utf8.encode('你好 hello\n再见');
      next = PickedPluginFile(
        name: '笔记.md',
        length: text.length,
        read: () async => text,
      );
      await tester.tap(find.text('选一个文件'));
      await waitFor(tester, find.text('笔记.md'));
      expect(find.text('4'), findsOneWidget); // 汉字
      expect(find.text('11'), findsOneWidget); // 全部字符
      expect(find.text('插件出错了'), findsNothing);
    }, variant: desktop);
  }, skip: skipWithoutJsEngine);

  group('几个插件', () {
    testWidgets('切来切去页面都留着，侧栏选中的是对的', (tester) async {
      final c = await pumpApp(
        tester,
        installed: [
          _counter(),
          _counter(id: 'other', title: '另一个'),
        ],
      );
      await go(tester, c, '/counter');
      await tester.tap(find.text('counter加一'));
      await tester.pumpAndSettle();
      final element = tester.element(find.text('counter=1'));

      await tester.tap(inSidebar('另一个'));
      await settleManyIo(tester);
      expect(find.text('other=0'), findsOneWidget);
      expect(find.text('counter=1'), findsNothing);
      // 留着，只是不显示
      expect(find.text('counter=1', skipOffstage: false), findsOneWidget);

      await tester.tap(inSidebar('计数'));
      await settleManyIo(tester);
      expect(tester.element(find.text('counter=1')), same(element));
      expect(path(c), '/counter');

      // 去原生模块再回来也一样
      await go(tester, c, '/music');
      await go(tester, c, '/counter');
      expect(tester.element(find.text('counter=1')), same(element));
    }, variant: desktop);

    testWidgets('关掉正在看的插件：回首页，页面销毁；存的数据还在', (tester) async {
      final c = await pumpApp(tester, installed: [_counter()]);
      await go(tester, c, '/counter');
      await tester.tap(find.text('counter加一'));
      await tester.pumpAndSettle();
      await c.read(moduleLayoutProvider.notifier).setEnabled('counter', false);
      await settleManyIo(tester);
      expect(path(c), '/home');
      expect(inSidebar('计数'), findsNothing);
      expect(find.byType(PluginView, skipOffstage: false), findsNothing);

      await c.read(moduleLayoutProvider.notifier).setEnabled('counter', true);
      await settleManyIo(tester);
      await go(tester, c, '/counter');
      expect(find.text('counter=1'), findsOneWidget);
    }, variant: desktop);
  }, skip: skipWithoutJsEngine);

  group('换版本和卸载', () {
    testWidgets('正在看的插件换了新版本：马上是新的，数据还在', (tester) async {
      final c = await pumpApp(tester);
      await install(tester, c, _counter());
      await go(tester, c, '/counter');
      await tester.tap(find.text('counter加一'));
      await tester.pumpAndSettle();

      await install(tester, c, _counter(version: '0.2.0', title: '新计数'));
      expect(path(c), '/counter');
      expect(find.text('新计数的页面'), findsOneWidget);
      expect(find.text('计数的页面', skipOffstage: false), findsNothing);
      expect(find.text('counter=1'), findsOneWidget);
      expect(inSidebar('新计数'), findsOneWidget);
      expect(
        c.read(moduleRegistryProvider).byId('counter')!.pluginInfo.version,
        '0.2.0',
      );
    }, variant: desktop);

    testWidgets('卸载正在看的插件：回首页，哪里都没有了，原生模块不受影响', (tester) async {
      final c = await pumpApp(tester);
      await install(tester, c, _counter());
      await go(tester, c, '/music');
      await go(tester, c, '/counter');
      unawaited(installer(c).uninstall('counter'));
      await settleManyIo(tester);
      expect(path(c), '/home');
      expect(inSidebar('计数'), findsNothing);
      expect(find.byType(PluginView, skipOffstage: false), findsNothing);
      expect((music.initCount, music.disposeCount), (1, 0));
      final store = c.read(pluginStoreProvider);
      final left = await tester.runAsync(() => store.loadAll(pluginL10n));
      expect(left!.plugins, isEmpty);

      // 再装回来
      await install(tester, c, _counter());
      await go(tester, c, '/counter');
      expect(find.text('counter=0'), findsOneWidget);
    }, variant: desktop);

    testWidgets('关掉以后卸载，重新装上是开着的', (tester) async {
      final c = await pumpApp(tester);
      await install(tester, c, _counter());
      await c.read(moduleLayoutProvider.notifier).setEnabled('counter', false);
      unawaited(installer(c).uninstall('counter'));
      await settleManyIo(tester);
      await install(tester, c, _counter());
      expect(c.read(moduleLayoutProvider).isEnabled('counter'), isTrue);
      expect(inSidebar('计数'), findsOneWidget);
    }, variant: desktop);

    testWidgets('关着的插件换新版本：还是关着的', (tester) async {
      final c = await pumpApp(tester);
      await install(tester, c, _counter());
      await c.read(moduleLayoutProvider.notifier).setEnabled('counter', false);
      await install(tester, c, _counter(version: '0.2.0'));
      expect(c.read(moduleLayoutProvider).isEnabled('counter'), isFalse);
    }, variant: desktop);

    testWidgets('隐藏着的、排过序的：装卸插件不影响原来的安排', (tester) async {
      final c = await pumpApp(tester);
      await c.read(moduleLayoutProvider.notifier).setHidden('music', true);
      await install(tester, c, _counter());
      expect(c.read(moduleLayoutProvider).hidden, {'music'});
      expect(c.read(moduleLayoutProvider).order.last, 'counter');
      unawaited(installer(c).uninstall('counter'));
      await settleManyIo(tester);
      expect(c.read(moduleLayoutProvider).hidden, {'music'});
    }, variant: desktop);
  }, skip: skipWithoutJsEngine);

  group('重名', () {
    testWidgets('和原生插件重名：不装，说清楚', (tester) async {
      final c = await pumpApp(tester);
      Object? error;
      unawaited(
        installer(c)
            .install(testPlugin('music'))
            .then((_) {}, onError: (Object e) => error = e),
      );
      await settleManyIo(tester);
      expect(error, isA<PluginFormatException>());
      expect('$error', contains('music'));
      expect(c.read(installedPluginsProvider), isEmpty);
      // 出错以后还能装别的
      await install(tester, c, testPlugin('other'));
      expect(c.read(installedPluginsProvider), hasLength(1));
    }, variant: desktop);

    testWidgets('装好的插件后来和原生插件重名：跳过它，App 照常启动', (tester) async {
      final c = await pumpApp(
        tester,
        installed: [testPlugin('music'), testPlugin('notes')],
      );
      expect(
        [for (final m in c.read(installedPluginsProvider)) m.id],
        ['notes'],
      );
      expect(c.read(moduleRegistryProvider).byId('music'), same(music));
    }, variant: desktop);
  });

  group('卡死', () {
    testWidgets('页面上说明，别的照常；点「重新启动」恢复', (tester) async {
      final c = await pumpApp(tester, installed: [_counter()]);
      await go(tester, c, '/counter');
      await tester.tap(find.text('counter加一'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('counter卡死'));
      await tester.pumpAndSettle();
      expect(find.text(pluginL10n.shell_pluginHung), findsOneWidget);
      // 停下来了，点什么都没反应，也不会再卡
      await tester.tap(find.text('counter加一'));
      await tester.pumpAndSettle();
      expect(find.text('counter=1'), findsOneWidget);

      await go(tester, c, '/music');
      expect(find.byType(TextField), findsOneWidget);
      await go(tester, c, '/counter');
      await tester.tap(find.text(pluginL10n.shell_pluginRestart));
      await settleManyIo(tester);
      expect(find.text(pluginL10n.shell_pluginHung), findsNothing);
      await tester.tap(find.text('counter加一'));
      await tester.pumpAndSettle();
      expect(find.text('counter=2'), findsOneWidget);
    }, variant: desktop);

    testWidgets('脚本写错：错误显示出来，App 不崩', (tester) async {
      await pumpApp(
        tester,
        installed: [
          testPlugin(
            'broken',
            manifest: {
              'homeWidget': {'title': '写错了'},
            },
            js: 'notDefined();',
          ),
        ],
      );
      expect(find.text(pluginL10n.shell_pluginProblems), findsOneWidget);
      expect(find.textContaining('notDefined'), findsOneWidget);
      expect(find.text('插件的小组件'), findsOneWidget);
    }, variant: desktop);
  }, skip: skipWithoutJsEngine);

  group('调试日志', () {
    PluginPackage logger() => testPlugin(
      'logger',
      manifest: {'name': '写日志'},
      ui:
          'import core; import mosaic;\n'
          'widget Page = PageFrame(title: "写日志", child: Column(children: [\n'
          '  Button(label: "出错", onPressed: event "bad" {}),\n'
          '  Button(label: "提醒", onPressed: event "warn" {}),\n'
          ']));',
      js:
          'console.log("开始了", 1);\n'
          'mosaic.log("第二条");\n'
          'mosaic.on("bad", () => { notDefined(); });\n'
          'mosaic.on("warn", () => {\n'
          '  console.warn("小心", { a: [1, "二"] }, null);\n'
          '  console.error(new TypeError("糟了"));\n'
          '});',
    );

    PluginLogBook book(ProviderContainer c) => c.read(pluginLogBookProvider);

    List<String> messages(ProviderContainer c, String id) => [
      for (final e in book(c).entries(id)) e.message,
    ];

    testWidgets('console.log、出错都记下来；插件管理里看、复制、清空', (tester) async {
      String? copied;
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map<Object?, Object?>)['text'] as String?;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      final c = await pumpApp(tester, installed: [logger()]);
      await go(tester, c, '/logger');
      await tester.tap(find.text('出错'));
      await tester.pumpAndSettle();
      final entries = book(c).entries('logger');
      expect(entries.map((e) => e.message), [
        '开始了 1',
        '第二条',
        contains('notDefined'),
      ]);
      expect(entries.map((e) => e.level), [
        PluginLogLevel.info,
        PluginLogLevel.info,
        PluginLogLevel.error,
      ]);

      await go(tester, c, '/settings/plugins/logger');
      expect(find.text(pluginL10n.settings_pluginLogsCount(3)), findsOneWidget);
      await tester.ensureVisible(find.text(pluginL10n.settings_pluginLogs));
      await tester.pumpAndSettle();
      await tester.tap(find.text(pluginL10n.settings_pluginLogs));
      await settleManyIo(tester);
      expect(find.byType(PluginLogsPage), findsOneWidget);
      expect(find.text('开始了 1'), findsOneWidget);
      expect(find.textContaining('notDefined'), findsOneWidget);

      await tester.tap(find.text(pluginL10n.settings_pluginLogsCopy));
      await tester.pumpAndSettle();
      expect(copied, formatPluginLogs(entries));
      expect(copied, contains('[error]'));

      await tester.tap(find.text(pluginL10n.settings_pluginLogsClear));
      await tester.pumpAndSettle();
      expect(book(c).entries('logger'), isEmpty);
      expect(find.text(pluginL10n.settings_pluginLogsEmpty), findsOneWidget);
      // 清空以后又有新的：马上显示出来
      await go(tester, c, '/logger');
      await tester.tap(find.text('出错'));
      await tester.pumpAndSettle();
      await go(tester, c, '/settings/plugins/logger/logs');
      expect(find.textContaining('notDefined'), findsOneWidget);
    }, variant: desktop);

    testWidgets('console.warn / error 是注意、错误，但不算插件出错；对象显示成 JSON', (
      tester,
    ) async {
      final c = await pumpApp(tester, installed: [logger()]);
      await go(tester, c, '/logger');
      await tester.tap(find.text('提醒'));
      await tester.pumpAndSettle();
      final entries = book(c).entries('logger').skip(2).toList();
      expect(entries.map((e) => e.level), [
        PluginLogLevel.warning,
        PluginLogLevel.error,
      ]);
      expect(entries[0].message, '小心 {"a":[1,"二"]} null');
      expect(entries[1].message, startsWith('TypeError: 糟了'));
      // 界面下面不出现「插件出错了」
      expect(find.text(pluginL10n.shell_pluginProblems), findsNothing);
    }, variant: desktop);

    testWidgets('出错时插件下面有「看日志」，点了打开这个插件的日志', (tester) async {
      final c = await pumpApp(tester, installed: [logger()]);
      await go(tester, c, '/logger');
      expect(find.text(pluginL10n.shell_pluginViewLogs), findsNothing);
      await tester.tap(find.text('出错'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(pluginL10n.shell_pluginViewLogs));
      await settleManyIo(tester);
      expect(path(c), '/settings/plugins/logger/logs');
      expect(find.text('第二条'), findsOneWidget);
    }, variant: desktop);

    testWidgets('卡住停下是「错误」，写明原因；重新启动也记一条', (tester) async {
      final c = await pumpApp(tester, installed: [_counter()]);
      await go(tester, c, '/counter');
      await tester.tap(find.text('counter卡死'));
      await tester.pumpAndSettle();
      final stop = book(c).entries('counter').last;
      expect(stop.level, PluginLogLevel.error);
      expect(stop.message, startsWith(pluginL10n.shell_pluginHung));
      await tester.tap(find.text(pluginL10n.shell_pluginRestart));
      await settleManyIo(tester);
      expect(
        messages(c, 'counter'),
        contains(pluginL10n.shell_pluginLogRestarted),
      );
    }, variant: desktop);

    testWidgets('装上记一条（改了再导入时看得出从哪开始）；卸载后清掉', (tester) async {
      final c = await pumpApp(tester);
      await install(tester, c, logger());
      expect(messages(c, 'logger'), [
        pluginL10n.shell_pluginLogInstalled('0.1.0'),
      ]);
      await go(tester, c, '/logger');
      expect(messages(c, 'logger'), hasLength(3));
      unawaited(installer(c).uninstall('logger'));
      await settleManyIo(tester);
      expect(book(c).entries('logger'), isEmpty);
    }, variant: desktop);
  }, skip: skipWithoutJsEngine);

  testWidgets('手机：装好后 Dock 里有，打开能用', (tester) async {
    final c = await pumpApp(tester, installed: [_counter()]);
    tester.view.physicalSize =
        const Size(390, 844) * tester.view.devicePixelRatio;
    await settleManyIo(tester);
    await go(tester, c, '/counter');
    await tester.tap(find.text('counter加一'));
    await tester.pumpAndSettle();
    expect(find.text('counter=1'), findsOneWidget);
    // Dock 放不下时在「更多」里，所以只看地址
    expect(path(c), '/counter');
  }, skip: skipWithoutJsEngine != null);

  testWidgets('不认识的地址回首页', (tester) async {
    final c = await pumpApp(tester);
    await go(tester, c, '/nothere');
    expect(path(c), '/home');
    await go(tester, c, '/nothere/deep');
    expect(path(c), '/home');
  });
}
