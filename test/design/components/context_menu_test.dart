import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/context_menu.dart';
import 'package:mosaic/design/icons/app_icons.dart';

import '../../helpers/theme_harness.dart';

void main() {
  late List<String> picked;

  Widget area() => AppContextMenu(
    entries: [
      AppMenuItem(
        label: '复制',
        icon: AppIcons.copy,
        shortcut: 'Ctrl C',
        onSelected: () => picked.add('复制'),
      ),
      AppMenuItem(
        label: '重命名',
        enabled: false,
        onSelected: () => picked.add('重命名'),
      ),
      const AppMenuDivider(),
      AppMenuItem(
        label: '删除',
        icon: AppIcons.trash,
        destructive: true,
        onSelected: () => picked.add('删除'),
      ),
    ],
    child: const SizedBox(width: 200, height: 100, child: Text('右键这里')),
  );

  setUp(() => picked = []);

  testWidgets('电脑上点右键弹出菜单，选中后关闭并执行', (tester) async {
    await pumpThemed(tester, area());
    await tester.tap(find.text('右键这里'), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    expect(find.text('Ctrl C'), findsOneWidget);

    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();
    expect(picked, ['删除']);
    expect(find.text('复制'), findsNothing);
  });

  testWidgets('禁用的菜单项点了没反应，点外面关闭菜单', (tester) async {
    await pumpThemed(tester, area());
    await tester.tap(find.text('右键这里'), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('重命名'));
    await tester.pumpAndSettle();
    expect(picked, isEmpty);
    expect(find.text('重命名'), findsOneWidget);

    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(find.text('重命名'), findsNothing);
  });

  testWidgets('手机上长按弹出菜单', (tester) async {
    await pumpThemed(tester, area(), formFactor: FormFactor.mobile);
    await tester.longPress(find.text('右键这里'));
    await tester.pumpAndSettle();
    expect(find.text('复制'), findsOneWidget);
  });

  testWidgets('靠近右下角弹出时，菜单不会超出屏幕', (tester) async {
    await pumpThemed(
      tester,
      Builder(
        builder: (context) => GestureDetector(
          onTap: () => showAppMenu(
            context,
            position: const Offset(790, 590),
            entries: [AppMenuItem(label: '复制', onSelected: () {})],
          ),
          child: const Text('打开'),
        ),
      ),
    );
    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();
    final rect = tester.getRect(find.text('复制'));
    expect(rect.right, lessThanOrEqualTo(800));
    expect(rect.bottom, lessThanOrEqualTo(600));
  });
}
