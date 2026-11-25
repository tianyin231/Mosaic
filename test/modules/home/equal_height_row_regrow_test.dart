import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/modules/home/ui/widgets/equal_height_row.dart';

void main() {
  testWidgets('格子里的内容后来变高了：整行重新量，不会溢出', (tester) async {
    final tall = ValueNotifier(false);
    addTearDown(tall.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: EqualHeightRow(
            spans: const [1, 1],
            columns: 2,
            gap: 8,
            children: [
              ValueListenableBuilder<bool>(
                valueListenable: tall,
                builder: (context, v, _) => SizedBox(height: v ? 120 : 40),
              ),
              const SizedBox(height: 60),
            ],
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byType(EqualHeightRow)).height, 60);
    tall.value = true;
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(EqualHeightRow)).height, 120);
  });
}
