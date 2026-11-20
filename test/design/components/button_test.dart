import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';

import '../../helpers/theme_harness.dart';

void main() {
  Color surfaceColor(WidgetTester tester) =>
      tester.widget<AnimatedSurface>(find.byType(AnimatedSurface)).color;

  AppTokens tokensOf(WidgetTester tester) =>
      tester.element(find.byType(AppButton)).tokens;

  testWidgets('点击按钮触发 onPressed', (tester) async {
    var taps = 0;
    await pumpThemed(
      tester,
      AppButton(label: '随机播放', icon: AppIcons.shuffle, onPressed: () => taps++),
    );
    await tester.tap(find.text('随机播放'));
    expect(taps, 1);
  });

  testWidgets('主按钮用强调色，悬停时颜色变化', (tester) async {
    await pumpThemed(
      tester,
      AppButton(
        label: '好',
        variant: AppButtonVariant.primary,
        onPressed: () {},
      ),
    );
    final colors = tokensOf(tester).colors;
    expect(surfaceColor(tester), colors.accentFill);
    await hover(tester, find.byType(AppButton));
    expect(surfaceColor(tester), colors.accentFillHover);
  });

  testWidgets('禁用时变淡，点了没反应', (tester) async {
    await pumpThemed(tester, const AppButton(label: '删除', onPressed: null));
    final opacity = tester.widget<Opacity>(
      find.ancestor(of: find.text('删除'), matching: find.byType(Opacity)),
    );
    expect(opacity.opacity, lessThan(1));
  });

  testWidgets('按钮高度：电脑 32，手机 44', (tester) async {
    await pumpThemed(tester, AppButton(label: 'A', onPressed: () {}));
    expect(tester.getSize(find.byType(AnimatedSurface)).height, 32);
    await pumpThemed(
      tester,
      AppButton(label: 'A', onPressed: () {}),
      formFactor: FormFactor.mobile,
    );
    expect(tester.getSize(find.byType(AnimatedSurface)).height, 44);
  });

  testWidgets('图标按钮：有读屏名字，选中时换成实心图标', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpThemed(
      tester,
      AppIconButton(
        icon: AppIcons.heart,
        selectedIcon: AppIcons.heartFill,
        tooltip: '收藏',
        selected: true,
        onPressed: () {},
      ),
    );
    expect(find.bySemanticsLabel('收藏'), findsOneWidget);
    expect(find.byIcon(AppIcons.heartFill), findsOneWidget);
    handle.dispose();
  });
}
