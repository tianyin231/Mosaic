import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/list_tile.dart';
import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/theme/appearance.dart';
import 'package:mosaic/design/tokens/spacing.dart';

import '../../helpers/theme_harness.dart';

void main() {
  Widget tile({VoidCallback? onTap, bool selected = false}) => SizedBox(
    width: 300,
    child: AppListTile(
      title: '晴天',
      subtitle: '周杰伦',
      icon: AppIcons.musicNotes,
      onTap: onTap,
      selected: selected,
    ),
  );

  testWidgets('显示标题和副标题，点击触发 onTap', (tester) async {
    var taps = 0;
    await pumpThemed(tester, tile(onTap: () => taps++));
    expect(find.text('晴天'), findsOneWidget);
    expect(find.text('周杰伦'), findsOneWidget);
    await tester.tap(find.text('晴天'));
    expect(taps, 1);
  });

  testWidgets('选中时用 accentSoft 底色和实心强调色文字', (tester) async {
    await pumpThemed(tester, tile(onTap: () {}, selected: true));
    final t = tester.element(find.byType(AppListTile)).tokens;
    expect(
      tester.widget<AnimatedSurface>(find.byType(AnimatedSurface)).color,
      t.colors.accentSoft,
    );
    expect(
      tester.widget<Text>(find.text('晴天')).style!.color,
      t.colors.accentInk,
    );
  });

  testWidgets('行高跟着界面密度和设备形态变化（单行时）', (tester) async {
    Widget tile() => const SizedBox(
      width: 300,
      child: AppListTile(title: '设置', icon: AppIcons.gearSix),
    );
    await pumpThemed(tester, tile());
    expect(tester.getSize(find.byType(AppListTile)).height, 42);

    await pumpThemed(
      tester,
      tile(),
      settings: const AppearanceSettings(density: UiDensity.compact),
    );
    expect(tester.getSize(find.byType(AppListTile)).height, 34);

    await pumpThemed(tester, tile(), formFactor: FormFactor.mobile);
    expect(tester.getSize(find.byType(AppListTile)).height, 60);
  });

  testWidgets('带副标题时内容比紧凑行高高，就自动撑开，不会被裁掉', (tester) async {
    await pumpThemed(
      tester,
      tile(),
      settings: const AppearanceSettings(density: UiDensity.compact),
    );
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(AppListTile)).height, greaterThan(34));
  });
}
