import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/design/components/text_field.dart';
import 'package:mosaic/design/icons/app_icons.dart';

import '../../helpers/theme_harness.dart';

void main() {
  Widget field({ValueChanged<String>? onChanged, bool enabled = true}) =>
      SizedBox(
        width: 300,
        child: AppTextField(
          placeholder: '搜索歌曲',
          icon: AppIcons.magnifyingGlass,
          clearable: true,
          enabled: enabled,
          onChanged: onChanged,
        ),
      );

  testWidgets('显示提示文字，输入内容时触发 onChanged', (tester) async {
    final values = <String>[];
    await pumpThemed(tester, field(onChanged: values.add));
    expect(find.text('搜索歌曲'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '晴天');
    expect(values, ['晴天']);
  });

  testWidgets('有内容时出现清空按钮，点了就清空', (tester) async {
    final values = <String>[];
    await pumpThemed(tester, field(onChanged: values.add));
    expect(find.byIcon(AppIcons.xCircleFill), findsNothing);

    await tester.enterText(find.byType(TextField), '晴天');
    await tester.pump();
    expect(find.byIcon(AppIcons.xCircleFill), findsOneWidget);

    await tester.tap(find.byIcon(AppIcons.xCircleFill));
    await tester.pump();
    expect(values.last, '');
    expect(find.byIcon(AppIcons.xCircleFill), findsNothing);
  });

  testWidgets('聚焦时显示焦点框', (tester) async {
    await pumpThemed(tester, field());
    CustomPaint ring() => tester.widget<CustomPaint>(
      find
          .descendant(
            of: find.byType(AppTextField),
            matching: find.byType(CustomPaint),
          )
          .first,
    );
    expect(ring().foregroundPainter, isNull);
    await tester.tap(find.byType(TextField));
    await tester.pump();
    expect(ring().foregroundPainter, isNotNull);
  });

  testWidgets('禁用时不能输入', (tester) async {
    await pumpThemed(tester, field(enabled: false));
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
  });
}
