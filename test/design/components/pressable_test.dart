import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/design/components/pressable.dart';

import '../../helpers/theme_harness.dart';

void main() {
  late Set<WidgetState> lastStates;

  Widget probe({VoidCallback? onPressed, FocusNode? focusNode}) => Pressable(
    onPressed: onPressed,
    focusNode: focusNode,
    builder: (context, states) {
      lastStates = states;
      return const SizedBox(width: 80, height: 32);
    },
  );

  testWidgets('点击触发 onPressed，按住时是 pressed 状态', (tester) async {
    var taps = 0;
    await pumpThemed(tester, probe(onPressed: () => taps++));

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(Pressable)),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(lastStates, contains(WidgetState.pressed));

    await gesture.up();
    await tester.pumpAndSettle();
    expect(taps, 1);
    expect(lastStates, isNot(contains(WidgetState.pressed)));
  });

  testWidgets('按下时缩小，松手后弹回 1', (tester) async {
    await pumpThemed(tester, probe(onPressed: () {}));
    double scale() => tester
        .widget<ScaleTransition>(
          find.descendant(
            of: find.byType(Pressable),
            matching: find.byType(ScaleTransition),
          ),
        )
        .scale
        .value;

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(Pressable)),
    );
    await tester.pumpAndSettle();
    expect(scale(), closeTo(0.97, 0.005));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(scale(), closeTo(1, 0.001));
  });

  testWidgets('鼠标悬停时是 hovered 状态', (tester) async {
    await pumpThemed(tester, probe(onPressed: () {}));
    await hover(tester, find.byType(Pressable));
    expect(lastStates, contains(WidgetState.hovered));
  });

  testWidgets('onPressed 为 null 时是禁用状态，点击没反应', (tester) async {
    await pumpThemed(tester, probe());
    expect(lastStates, contains(WidgetState.disabled));
    await hover(tester, find.byType(Pressable));
    await tester.tap(find.byType(Pressable));
    await tester.pumpAndSettle();
    expect(lastStates, isNot(contains(WidgetState.hovered)));
  });

  testWidgets('键盘焦点在上面时，回车和空格都能触发', (tester) async {
    var taps = 0;
    final node = FocusNode();
    addTearDown(node.dispose);
    await pumpThemed(tester, probe(onPressed: () => taps++, focusNode: node));

    node.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(taps, 2);
  });
}
