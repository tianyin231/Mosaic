import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/design/components/toast.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/tokens/motion.dart';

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
}
