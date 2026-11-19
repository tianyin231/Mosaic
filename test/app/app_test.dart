import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/app/app.dart';

void main() {
  testWidgets('空壳能启动并显示应用名', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: MosaicApp()));
    await tester.pumpAndSettle();

    expect(find.text('Mosaic'), findsOneWidget);
  });
}
