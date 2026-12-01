import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/design/components/adaptive_grid.dart';
import 'package:mosaic/design/components/progress.dart';
import 'package:mosaic/design/tokens/controls.dart';

import '../../helpers/theme_harness.dart';

void main() {
  SemanticsData semantics(WidgetTester tester, Type type) =>
      tester.getSemantics(find.byType(type)).getSemanticsData();

  testWidgets('进度条：占满宽度，读屏读名字和百分比', (tester) async {
    await pumpThemed(
      tester,
      const SizedBox(
        width: 200,
        child: AppProgressBar(value: 0.426, semanticLabel: '下载'),
      ),
    );
    expect(
      tester.getSize(find.byType(AppProgressBar)),
      const Size(200, ControlSizes.progressBarHeight),
    );
    final data = semantics(tester, AppProgressBar);
    expect(data.label, '下载');
    expect(data.value, '43%');
  });

  testWidgets('超出 0–1、不是数：按边界算，不报错', (tester) async {
    for (final (value, text) in [
      (-1.0, '0%'),
      (2.0, '100%'),
      (double.nan, '0%'),
      (double.infinity, '100%'),
    ]) {
      await pumpThemed(
        tester,
        SizedBox(width: 100, child: AppProgressBar(value: value)),
      );
      await tester.pumpAndSettle();
      expect(semantics(tester, AppProgressBar).value, text, reason: '$value');
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('环形：大小、中间的内容', (tester) async {
    await pumpThemed(
      tester,
      const AppProgressRing(value: 0.5, size: 120, child: Text('12:00')),
    );
    expect(tester.getSize(find.byType(AppProgressRing)), const Size(120, 120));
    expect(
      tester.getCenter(find.text('12:00')),
      tester.getCenter(find.byType(AppProgressRing)),
    );
  });

  group('网格', () {
    test('能放几列放几列，至少一列', () {
      expect(AdaptiveGrid.columnsFor(400, 100, 10), 3);
      expect(AdaptiveGrid.columnsFor(430, 100, 10), 4);
      expect(AdaptiveGrid.columnsFor(50, 100, 10), 1);
      expect(AdaptiveGrid.columnsFor(double.infinity, 100, 10), 1);
      expect(AdaptiveGrid.columnsFor(400, 0, 10), 1);
    });

    testWidgets('一行里等高，最后一行不拉宽', (tester) async {
      await pumpThemed(
        tester,
        SizedBox(
          width: 320,
          child: AdaptiveGrid(
            minItemWidth: 100,
            gap: 10,
            children: [
              for (var i = 0; i < 4; i++)
                DecoratedBox(
                  key: ValueKey(i),
                  decoration: const BoxDecoration(),
                  child: SizedBox(height: i == 1 ? 80 : 40),
                ),
            ],
          ),
        ),
      );
      Size size(int i) => tester.getSize(find.byKey(ValueKey(i)));
      expect(size(0), const Size(100, 80));
      expect(size(1), const Size(100, 80));
      expect(size(3), const Size(100, 40));
      expect(
        tester.getTopLeft(find.byKey(const ValueKey(3))).dy -
            tester.getTopLeft(find.byKey(const ValueKey(0))).dy,
        90,
      );
    });
  });
}
