import 'package:flutter/rendering.dart';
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

  testWidgets('地方不够时字缩小一点、不截断；够的时候照原样（UI-5）', (tester) async {
    Widget five(double? width) => Align(
      alignment: Alignment.topLeft,
      child: SizedBox(
        width: width,
        child: SegmentedControl<int>(
          segments: [
            for (final (i, label) in ['歌曲', '专辑', '艺人', '文件夹', '歌单'].indexed)
              AppSegment(value: i, label: label),
          ],
          selected: 0,
          onChanged: (_) {},
        ),
      ),
    );
    final label = find.text('文件夹');

    // 电脑窗口拖到最窄时音乐页顶上的宽度：一段放不下「文件夹」三个字加两边的空
    await pumpThemed(tester, five(300));
    expect(
      tester.renderObject<RenderParagraph>(label).didExceedMaxLines,
      isFalse,
    );
    final cell = tester.getRect(
      find.ancestor(of: label, matching: find.byType(Expanded)),
    );
    final shown = tester.getRect(label);
    expect(shown.width, lessThan(tester.getSize(label).width));
    expect(shown.left, greaterThanOrEqualTo(cell.left));
    expect(shown.right, lessThanOrEqualTo(cell.right));

    // 地方够：不缩小
    await pumpThemed(tester, five(null));
    expect(tester.getRect(label).width, tester.getSize(label).width);
  });
}
