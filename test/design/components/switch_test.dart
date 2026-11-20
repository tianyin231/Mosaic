import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/switch.dart';

import '../../helpers/theme_harness.dart';

/// 有状态的外壳：模拟真实用法（onChanged 里改 value）。
class _Host extends StatefulWidget {
  const _Host({this.onChanged});

  final ValueChanged<bool>? onChanged;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  bool value = false;

  @override
  Widget build(BuildContext context) => AppSwitch(
    value: value,
    semanticLabel: '音乐模块',
    onChanged: (v) {
      setState(() => value = v);
      widget.onChanged?.call(v);
    },
  );
}

void main() {
  testWidgets('点击切换开关', (tester) async {
    final changes = <bool>[];
    await pumpThemed(tester, _Host(onChanged: changes.add));
    await tester.tap(find.byType(AppSwitch));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(AppSwitch));
    await tester.pumpAndSettle();
    expect(changes, [true, false]);
  });

  testWidgets('按住滑块往右拖可以打开', (tester) async {
    final changes = <bool>[];
    await pumpThemed(tester, _Host(onChanged: changes.add));
    await tester.drag(find.byType(AppSwitch), const Offset(30, 0));
    await tester.pumpAndSettle();
    expect(changes, [true]);
  });

  testWidgets('禁用时点了没反应', (tester) async {
    await pumpThemed(tester, const AppSwitch(value: true, onChanged: null));
    await tester.tap(find.byType(AppSwitch));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('读屏软件能读出开关状态', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpThemed(tester, const _Host());
    expect(
      tester.getSemantics(find.byType(AppSwitch)),
      matchesSemantics(
        label: '音乐模块',
        hasToggledState: true,
        isToggled: false,
        hasEnabledState: true,
        isEnabled: true,
        isFocusable: true,
        hasTapAction: true,
        hasFocusAction: true,
      ),
    );
    handle.dispose();
  });

  testWidgets('尺寸：电脑 40 × 24，手机 50 × 30', (tester) async {
    await pumpThemed(tester, const AppSwitch(value: false, onChanged: null));
    expect(tester.getSize(find.byType(AppSwitch)), const Size(40, 24));
    await pumpThemed(
      tester,
      const AppSwitch(value: false, onChanged: null),
      formFactor: FormFactor.mobile,
    );
    expect(tester.getSize(find.byType(AppSwitch)), const Size(50, 30));
  });
}
