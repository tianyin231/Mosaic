import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/toast.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_theme.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/theme/appearance.dart';
import 'package:mosaic/design/tokens/motion.dart';
import 'package:mosaic/l10n/l10n.dart';

import '../../helpers/theme_harness.dart';

void main() {
  Widget trigger(String message) => Builder(
    builder: (context) => GestureDetector(
      onTap: () => AppToast.show(context, message, icon: AppIcons.checkCircle),
      child: Text('show $message'),
    ),
  );

  tearDown(AppToast.dismiss);

  testWidgets('显示后过一会儿自动消失', (tester) async {
    await pumpThemed(tester, trigger('已复制'));
    await tester.tap(find.text('show 已复制'));
    await tester.pumpAndSettle();
    expect(find.text('已复制'), findsOneWidget);

    await tester.pump(AppMotion.toastDuration);
    await tester.pumpAndSettle();
    expect(find.text('已复制'), findsNothing);
  });

  testWidgets('新的提示会替换旧的', (tester) async {
    await pumpThemed(
      tester,
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [trigger('第一条'), trigger('第二条')],
      ),
    );
    await tester.tap(find.text('show 第一条'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('show 第二条'));
    await tester.pumpAndSettle();
    expect(find.text('第一条'), findsNothing);
    expect(find.text('第二条'), findsOneWidget);
    await tester.pump(AppMotion.toastDuration);
    await tester.pumpAndSettle();
  });

  testWidgets('点一下提前关闭', (tester) async {
    await pumpThemed(tester, trigger('已保存'));
    await tester.tap(find.text('show 已保存'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('已保存'));
    await tester.pumpAndSettle();
    expect(find.text('已保存'), findsNothing);
  });

  testWidgets('传入的 context 是导航栈本身（命令执行时就是这样）也能显示', (tester) async {
    final navigatorKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigatorKey,
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: appSupportedLocales,
        theme: AppTheme.build(
          brightness: Brightness.light,
          settings: const AppearanceSettings(),
          formFactor: FormFactor.desktop,
          backdrop: WindowBackdrop.solid,
        ),
        home: const SizedBox(),
      ),
    );
    AppToast.show(navigatorKey.currentContext!, '来自命令');
    await tester.pumpAndSettle();
    expect(find.text('来自命令'), findsOneWidget);
    await tester.pump(AppMotion.toastDuration);
    await tester.pumpAndSettle();
  });
}
