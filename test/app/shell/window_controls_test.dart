import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/app.dart';
import 'package:mosaic/app/shell/branch_switcher.dart';
import 'package:mosaic/app/shell/toolbar_search.dart';
import 'package:mosaic/app/shell/window_controls.dart';
import 'package:mosaic/core/platform/window/desktop_window.dart';
import 'package:mosaic/core/services/notifications/system_notifications.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/theme/appearance.dart';
import 'package:mosaic/design/tokens/backgrounds.dart';

import '../../helpers/app_harness.dart';
import '../../helpers/fake_desktop_window.dart';
import '../../helpers/fake_module.dart';
import '../../helpers/notifications.dart';

void main() {
  Future<ProviderContainer> pumpApp(
    WidgetTester tester, {
    DesktopWindow? window,
    SystemNotifications? notifications,
    Size size = const Size(1280, 800),
  }) async {
    tester.view.physicalSize = size * tester.view.devicePixelRatio;
    addTearDown(tester.view.resetPhysicalSize);
    final c = ProviderContainer(
      overrides: [
        ...testAppOverrides(modules: [FakeModule('music')]),
        desktopWindowProvider.overrideWithValue(window),
        if (notifications != null)
          systemNotificationsProvider.overrideWithValue(notifications),
      ],
    );
    addTearDown(c.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: c, child: const MosaicApp()),
    );
    await tester.pumpAndSettle();
    return c;
  }

  testWidgets('手机上（没有窗口）不画窗口按钮', (tester) async {
    await pumpApp(tester);
    expect(find.byType(MacWindowDots), findsNothing);
    expect(find.byType(WindowsCaptionButtons), findsNothing);
  });

  testWidgets('默认是左上角的 mac 圆点，三个按钮各管各的', (tester) async {
    final window = FakeDesktopWindow();
    await pumpApp(tester, window: window);
    expect(find.byType(MacWindowDots), findsOneWidget);
    expect(find.byType(WindowsCaptionButtons), findsNothing);

    await tester.tap(find.bySemanticsLabel('最小化'));
    await tester.tap(find.bySemanticsLabel('最大化'));
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('还原'));
    await tester.tap(find.bySemanticsLabel('关闭'));
    expect(window.calls, [
      'minimize',
      'toggleMaximize',
      'toggleMaximize',
      'close',
    ]);
  });

  testWidgets('选「Windows 原生」时，按钮在右上角；最大化后图标变成「还原」', (tester) async {
    final window = FakeDesktopWindow();
    final c = await pumpApp(tester, window: window);
    await c
        .read(appearanceProvider.notifier)
        .update((s) => s.copyWith(windowControls: WindowControlsStyle.windows));
    await tester.pumpAndSettle();
    expect(find.byType(WindowsCaptionButtons), findsOneWidget);
    expect(find.byType(MacWindowDots), findsNothing);
    // 贴着窗口最右边、最上边（工具栏中间的搜索框不能把它挤到中间去）
    final buttons = tester.getRect(find.byType(WindowsCaptionButtons));
    expect(buttons.right, closeTo(1280, 0.5));
    expect(buttons.top, closeTo(0, 0.5));
    // 搜索框在内容区的正中间
    final content = tester.getRect(find.byType(BranchSwitcher));
    final search = tester.getRect(find.byType(ToolbarSearch));
    expect(search.center.dx, closeTo(content.center.dx, 1));

    expect(find.byIcon(AppIcons.square), findsOneWidget);
    await tester.tap(find.byIcon(AppIcons.square));
    await tester.pump();
    expect(find.byIcon(AppIcons.copy), findsOneWidget);
  });

  testWidgets('macOS 用系统自己的按钮，我们不画', (tester) async {
    await pumpApp(tester, window: FakeDesktopWindow(usesNativeButtons: true));
    expect(find.byType(MacWindowDots), findsNothing);
    expect(find.byType(WindowsCaptionButtons), findsNothing);
  });

  testWidgets('按住标题栏拖动会拖动窗口，双击最大化', (tester) async {
    final window = FakeDesktopWindow();
    await pumpApp(tester, window: window);
    final title = find.byType(WindowDragArea).first;
    await tester.drag(title, const Offset(50, 20));
    expect(window.calls, contains('startDragging'));

    await tester.tap(title);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(title);
    await tester.pumpAndSettle();
    expect(window.calls, contains('toggleMaximize'));
  });

  testWidgets('窗口拖窄成 Dock 布局时，顶部还有标题栏和窗口按钮', (tester) async {
    await pumpApp(
      tester,
      window: FakeDesktopWindow(),
      size: const Size(400, 800),
    );
    expect(find.byType(MacWindowDots), findsOneWidget);
  });

  group('窗口材质', () {
    testWidgets('默认请求亚克力；系统支持时窗口透出桌面，底色不画', (tester) async {
      final window = FakeDesktopWindow();
      await pumpApp(tester, window: window);
      expect(window.materialRequests.first, (WindowMaterial.acrylic, false));
      final t = shellTokens(tester);
      expect(t.seeThrough, isTrue);
      expect(t.colors.content.a, lessThan(1));
      // 系统已经模糊过桌面，侧栏不再叠一层 App 内部的模糊
      expect(t.backdrop, WindowBackdrop.desktop);
      expect(t.sidebarBlurs, isFalse);
    });

    testWidgets('系统不支持（比如 Windows 10 选云母）时退回不透明', (tester) async {
      final window = FakeDesktopWindow(supported: const {});
      await pumpApp(tester, window: window);
      final t = shellTokens(tester);
      expect(t.seeThrough, isFalse);
      expect(t.colors.content.a, 1);
    });

    testWidgets('切到深色时，材质跟着换成深色', (tester) async {
      final window = FakeDesktopWindow();
      final c = await pumpApp(tester, window: window);
      await c
          .read(appearanceProvider.notifier)
          .update((s) => s.copyWith(themeMode: ThemeMode.dark));
      await tester.pumpAndSettle();
      expect(window.materialRequests.last, (WindowMaterial.acrylic, true));
    });

    testWidgets('切到不透明时，先画实色底再去掉系统材质（不闪黑）', (tester) async {
      final window = FakeDesktopWindow();
      final c = await pumpApp(tester, window: window);
      bool? seeThroughWhenRemoved;
      window.onSetMaterial = (material) {
        if (material != WindowMaterial.opaque) return;
        seeThroughWhenRemoved = shellTokens(tester).seeThrough;
      };
      await c
          .read(appearanceProvider.notifier)
          .update((s) => s.copyWith(windowMaterial: WindowMaterial.opaque));
      await tester.pumpAndSettle();
      expect(window.materialRequests.last.$1, WindowMaterial.opaque);
      expect(seeThroughWhenRemoved, isFalse);
    });

    testWidgets('从不透明切到亚克力时，系统材质设好之后界面才变透明', (tester) async {
      final window = FakeDesktopWindow();
      final c = await pumpApp(tester, window: window);
      await c
          .read(appearanceProvider.notifier)
          .update((s) => s.copyWith(windowMaterial: WindowMaterial.opaque));
      await tester.pumpAndSettle();
      bool? seeThroughWhenApplied;
      window.onSetMaterial = (material) {
        seeThroughWhenApplied = shellTokens(tester).seeThrough;
      };
      await c
          .read(appearanceProvider.notifier)
          .update((s) => s.copyWith(windowMaterial: WindowMaterial.acrylic));
      await tester.pumpAndSettle();
      expect(seeThroughWhenApplied, isFalse);
      expect(shellTokens(tester).seeThrough, isTrue);
    });

    // Windows 上初始化系统通知之后材质会丢掉、露出黑底，用户切一次深色再切回来才好
    testWidgets('系统通知初始化好以后，材质按相反的深浅色设一次再设回来', (tester) async {
      final window = FakeDesktopWindow();
      final system = FakeSystemNotifications();
      await pumpApp(tester, window: window, notifications: system);
      expect(window.materialRequests, [(WindowMaterial.acrylic, false)]);
      await system.prepare();
      await tester.pumpAndSettle();
      expect(window.materialRequests, [
        (WindowMaterial.acrylic, false),
        (WindowMaterial.acrylic, true),
        (WindowMaterial.acrylic, false),
      ]);
      expect(shellTokens(tester).seeThrough, isTrue);
    });

    testWidgets('启动前就初始化好了：等启动时的材质设好以后再刷新', (tester) async {
      // 和真的窗口一样，设材质要一点时间：刷新不能插到启动时那次的中间
      final window = FakeDesktopWindow(
        latency: const Duration(milliseconds: 50),
      );
      final system = FakeSystemNotifications();
      await system.prepare();
      final c = await pumpApp(tester, window: window, notifications: system);
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(window.materialRequests, [
        (WindowMaterial.acrylic, false),
        (WindowMaterial.acrylic, true),
        (WindowMaterial.acrylic, false),
      ]);
      // 深色时也一样，最后停在深色
      await c
          .read(appearanceProvider.notifier)
          .update((s) => s.copyWith(themeMode: ThemeMode.dark));
      await tester.pumpAndSettle();
      expect(window.materialRequests.last, (WindowMaterial.acrylic, true));
    });

    testWidgets('不透明（没有系统材质）时不用刷新', (tester) async {
      final window = FakeDesktopWindow(supported: const {});
      final system = FakeSystemNotifications();
      await pumpApp(tester, window: window, notifications: system);
      final before = window.materialRequests.length;
      await system.prepare();
      await tester.pumpAndSettle();
      expect(window.materialRequests.length, before);
    });

    testWidgets('连续快速切换，最后系统上是最后选的那个', (tester) async {
      final window = FakeDesktopWindow();
      final c = await pumpApp(tester, window: window);
      final notifier = c.read(appearanceProvider.notifier);
      for (final m in [
        WindowMaterial.opaque,
        WindowMaterial.mica,
        WindowMaterial.transparent,
      ]) {
        await notifier.update((s) => s.copyWith(windowMaterial: m));
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(window.materialRequests.last.$1, WindowMaterial.transparent);
      expect(shellTokens(tester).seeThrough, isTrue);
    });

    testWidgets('有背景图时系统材质自动关掉，背景图选回「无」后恢复', (tester) async {
      final window = FakeDesktopWindow();
      final c = await pumpApp(tester, window: window);
      await c
          .read(appearanceProvider.notifier)
          .update((s) => s.copyWith(background: AppBackground.aurora));
      await tester.pumpAndSettle();
      expect(window.materialRequests.last.$1, WindowMaterial.opaque);
      // 用户选的材质还在
      expect(c.read(appearanceProvider).windowMaterial, WindowMaterial.acrylic);

      await c
          .read(appearanceProvider.notifier)
          .update((s) => s.copyWith(background: AppBackground.none));
      await tester.pumpAndSettle();
      expect(window.materialRequests.last.$1, WindowMaterial.acrylic);
      final t = shellTokens(tester);
      expect(t.backdrop, WindowBackdrop.desktop);
    });
  });
}
