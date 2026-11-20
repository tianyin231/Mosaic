import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/design/components/segmented_control.dart';
import 'package:mosaic/design/components/surface.dart';

import '../../helpers/theme_harness.dart';

class _Host extends StatefulWidget {
  const _Host();

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  ThemeMode mode = ThemeMode.system;

  @override
  Widget build(BuildContext context) => SegmentedControl<ThemeMode>(
    segments: const [
      AppSegment(value: ThemeMode.light, label: '浅色'),
      AppSegment(value: ThemeMode.dark, label: '深色'),
      AppSegment(value: ThemeMode.system, label: '跟随系统'),
    ],
    selected: mode,
    onChanged: (m) => setState(() => mode = m),
  );
}

void main() {
  testWidgets('点一段就选中它，选中块滑过去', (tester) async {
    await pumpThemed(tester, const _Host());
    final thumb = find
        .descendant(
          of: find.byType(FractionallySizedBox),
          matching: find.byType(AppSurface),
        )
        .first;
    final before = tester.getCenter(thumb).dx;

    await tester.tap(find.text('浅色'));
    await tester.pumpAndSettle();
    final after = tester.getCenter(thumb).dx;
    expect(after, lessThan(before));
    expect(
      tester.getCenter(thumb).dx,
      closeTo(tester.getCenter(find.text('浅色')).dx, 1),
    );
  });

  testWidgets('每一段一样宽', (tester) async {
    await pumpThemed(tester, const _Host());
    final widths = [
      for (final label in ['浅色', '深色', '跟随系统'])
        tester
            .getSize(
              find.ancestor(
                of: find.text(label),
                matching: find.byType(Expanded),
              ),
            )
            .width,
    ];
    expect(widths.toSet().length, 1);
  });

  testWidgets('读屏软件能知道哪一段选中了', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpThemed(tester, const _Host());
    expect(
      tester.getSemantics(find.text('跟随系统')),
      isSemantics(isSelected: true, isButton: true),
    );
    expect(
      tester.getSemantics(find.text('浅色')),
      isSemantics(isSelected: false),
    );
    handle.dispose();
  });
}
