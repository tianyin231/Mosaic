import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/design/components/color_picker.dart';

import '../../helpers/theme_harness.dart';

class _Host extends StatefulWidget {
  const _Host({required this.changes});

  final List<Color> changes;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  Color color = const Color(0xFFFF0000);

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 300,
    child: AppColorPicker(
      color: color,
      onChanged: (c) {
        setState(() => color = c);
        widget.changes.add(c);
      },
    ),
  );
}

void main() {
  test('十六进制色号的解析和输出', () {
    expect(AppColorPicker.parseHex('#12ab34'), const Color(0xFF12AB34));
    expect(AppColorPicker.parseHex('12AB34'), const Color(0xFF12AB34));
    expect(AppColorPicker.parseHex(' #12ab34 '), const Color(0xFF12AB34));
    expect(AppColorPicker.parseHex('#12ab3'), isNull);
    expect(AppColorPicker.parseHex('#12ab3g'), isNull);
    expect(AppColorPicker.toHex(const Color(0xFF0A7AFF)), '#0A7AFF');
  });

  testWidgets('点方块左下角是黑色，右上角是纯色', (tester) async {
    final changes = <Color>[];
    await pumpThemed(tester, _Host(changes: changes));
    final plane = tester.getRect(find.bySemanticsLabel('饱和度'));
    await tester.tapAt(plane.bottomLeft + const Offset(1, -1));
    await tester.pump();
    expect(HSVColor.fromColor(changes.last).value, lessThan(0.02));
    await tester.tapAt(plane.topRight + const Offset(-1, 1));
    await tester.pump();
    final hsv = HSVColor.fromColor(changes.last);
    expect(hsv.saturation, greaterThan(0.98));
    expect(hsv.value, greaterThan(0.98));
    expect(hsv.hue, closeTo(0, 1)); // 还是红色
  });

  testWidgets('拖到灰色再拖回来，色相不丢', (tester) async {
    final changes = <Color>[];
    await pumpThemed(tester, _Host(changes: changes));
    await tester.enterText(find.byType(EditableText), '#3366CC');
    await tester.pump();
    final hue = HSVColor.fromColor(changes.last).hue;
    final plane = tester.getRect(find.bySemanticsLabel('饱和度'));
    await tester.tapAt(plane.topLeft + const Offset(1, 1)); // 白色（饱和度 0）
    await tester.pump();
    await tester.tapAt(plane.topRight + const Offset(-1, 1));
    await tester.pump();
    expect(HSVColor.fromColor(changes.last).hue, closeTo(hue, 1));
  });

  testWidgets('色相条：点中间是青色（180°）', (tester) async {
    final changes = <Color>[];
    await pumpThemed(tester, _Host(changes: changes));
    final bar = tester.getRect(find.bySemanticsLabel('色相'));
    await tester.tapAt(bar.center);
    await tester.pump();
    expect(HSVColor.fromColor(changes.last).hue, closeTo(180, 2));
  });

  testWidgets('输入框：格式对了才生效；拖动时输入框跟着变', (tester) async {
    final changes = <Color>[];
    await pumpThemed(tester, _Host(changes: changes));
    await tester.enterText(find.byType(EditableText), '#12ab3');
    await tester.pump();
    expect(changes, isEmpty);
    await tester.enterText(find.byType(EditableText), '#12ab34');
    await tester.pump();
    expect(changes.last, const Color(0xFF12AB34));

    final bar = tester.getRect(find.bySemanticsLabel('色相'));
    await tester.tapAt(bar.centerLeft + const Offset(2, 0));
    await tester.pump();
    final text = tester.widget<EditableText>(find.byType(EditableText));
    expect(text.controller.text, AppColorPicker.toHex(changes.last));
  });
}
