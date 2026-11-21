import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/slider.dart';
import 'package:mosaic/design/tokens/controls.dart';

import '../../helpers/theme_harness.dart';

/// 有状态的外壳：模拟真实用法（onChanged 里改 value）。
class _Host extends StatefulWidget {
  const _Host({this.changes, this.ends, this.enabled = true});

  final List<double>? changes;
  final List<double>? ends;
  final bool enabled;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  double value = 30;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 218, // 滑块直径 18，可以走 200
    child: AppSlider(
      value: value,
      min: 0,
      max: 100,
      step: 5,
      semanticLabel: '透明度',
      semanticValue: (v) => '${v.round()}%',
      onChanged: widget.enabled
          ? (v) {
              setState(() => value = v);
              widget.changes?.add(v);
            }
          : null,
      onChangeEnd: widget.ends?.add,
    ),
  );
}

void main() {
  testWidgets('点轨道直接跳过去，松手时调用 onChangeEnd', (tester) async {
    final changes = <double>[];
    final ends = <double>[];
    await pumpThemed(tester, _Host(changes: changes, ends: ends));
    final box = tester.getRect(find.byType(AppSlider));
    // 左边留了半个滑块（9），所以 9 + 200 × 0.8 = 169 处是 80
    await tester.tapAt(Offset(box.left + 169, box.center.dy));
    await tester.pumpAndSettle();
    expect(changes.last, 80);
    expect(ends, [80]);
  });

  testWidgets('拖动跟手、对齐到格子，松手只调用一次 onChangeEnd', (tester) async {
    final changes = <double>[];
    final ends = <double>[];
    await pumpThemed(tester, _Host(changes: changes, ends: ends));
    final box = tester.getRect(find.byType(AppSlider));
    final gesture = await tester.startGesture(
      Offset(box.left + 69, box.center.dy), // 30 的位置
    );
    await gesture.moveBy(const Offset(30, 0));
    await tester.pump();
    await gesture.moveBy(
      const Offset(52, 0),
    ); // 停在 151：(151 − 9) / 200 = 71% → 对齐到 70
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(changes.last, 70);
    expect(changes.every((v) => v % 5 == 0), isTrue);
    expect(ends, [70]);
  });

  testWidgets('键盘方向键每次走一格，Home / End 到两头', (tester) async {
    final ends = <double>[];
    await pumpThemed(tester, _Host(ends: ends));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    for (final key in [
      LogicalKeyboardKey.arrowRight,
      LogicalKeyboardKey.arrowRight,
      LogicalKeyboardKey.arrowLeft,
      LogicalKeyboardKey.end,
      LogicalKeyboardKey.home,
    ]) {
      await tester.sendKeyEvent(key);
      await tester.pump();
    }
    expect(ends, [35, 40, 35, 100, 0]);
  });

  testWidgets('读屏能读出名字和值，也能调节', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpThemed(tester, const _Host());
    expect(
      tester.getSemantics(find.byType(AppSlider)),
      isSemantics(
        label: '透明度',
        value: '30%',
        increasedValue: '35%',
        decreasedValue: '25%',
        isSlider: true,
        hasIncreaseAction: true,
        hasDecreaseAction: true,
      ),
    );
    handle.dispose();
  });

  testWidgets('禁用时点了没反应', (tester) async {
    final ends = <double>[];
    await pumpThemed(tester, _Host(ends: ends, enabled: false));
    final box = tester.getRect(find.byType(AppSlider));
    await tester.tapAt(Offset(box.left + 169, box.center.dy));
    await tester.pumpAndSettle();
    expect(ends, isEmpty);
  });

  testWidgets('手机上整体高 44，满足最小点击区域', (tester) async {
    await pumpThemed(tester, const _Host(), formFactor: FormFactor.mobile);
    expect(
      tester.getSize(find.byType(AppSlider)).height,
      ControlSizes.mobile.sliderHeight,
    );
  });
}
