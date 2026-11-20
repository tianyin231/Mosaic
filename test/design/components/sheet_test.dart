import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/sheet.dart';

import '../../helpers/theme_harness.dart';

void main() {
  Future<void> openSheet(
    WidgetTester tester, {
    required Size size,
    FormFactor formFactor = FormFactor.desktop,
    void Function(String?)? onResult,
  }) async {
    await pumpThemed(
      tester,
      Builder(
        builder: (context) => AppButton(
          label: '打开',
          onPressed: () async {
            final result = await showAppSheet<String>(
              context,
              builder: (context) => Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Sheet 内容'),
                  AppButton(
                    label: '好',
                    onPressed: () => Navigator.of(context).pop('ok'),
                  ),
                ],
              ),
            );
            onResult?.call(result);
          },
        ),
      ),
      size: size,
      formFactor: formFactor,
    );
    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();
  }

  testWidgets('宽屏：居中弹窗，点按钮关闭并返回结果', (tester) async {
    String? result;
    await openSheet(
      tester,
      size: const Size(1200, 800),
      onResult: (r) => result = r,
    );
    expect(find.text('Sheet 内容'), findsOneWidget);
    // 居中显示
    expect(tester.getCenter(find.text('Sheet 内容')).dx, closeTo(600, 1));
    await tester.tap(find.text('好'));
    await tester.pumpAndSettle();
    expect(find.text('Sheet 内容'), findsNothing);
    expect(result, 'ok');
  });

  testWidgets('点后面的遮罩可以关闭', (tester) async {
    await openSheet(tester, size: const Size(1200, 800));
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(find.text('Sheet 内容'), findsNothing);
  });

  testWidgets('窄屏：从底部出来，往下拖可以关闭', (tester) async {
    await openSheet(
      tester,
      size: const Size(390, 844),
      formFactor: FormFactor.mobile,
    );
    final content = find.text('Sheet 内容');
    expect(tester.getCenter(content).dy, greaterThan(844 / 2));

    await tester.fling(content, const Offset(0, 300), 1500);
    await tester.pumpAndSettle();
    expect(content, findsNothing);
  });

  testWidgets('窄屏：轻轻往下拖一点，松手会弹回去', (tester) async {
    await openSheet(
      tester,
      size: const Size(390, 844),
      formFactor: FormFactor.mobile,
    );
    final content = find.text('Sheet 内容');
    final before = tester.getCenter(content).dy;
    await tester.timedDrag(
      content,
      const Offset(0, 20),
      const Duration(milliseconds: 500),
    );
    await tester.pumpAndSettle();
    expect(content, findsOneWidget);
    expect(tester.getCenter(content).dy, closeTo(before, 0.5));
  });
}
