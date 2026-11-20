import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';

void main() {
  test('导航方式只按窗口宽度决定（DESIGN.md 第 9 节）', () {
    expect(AppLayout.navStyleFor(390), NavStyle.dock);
    expect(AppLayout.navStyleFor(599.9), NavStyle.dock);
    expect(AppLayout.navStyleFor(600), NavStyle.rail);
    expect(AppLayout.navStyleFor(999.9), NavStyle.rail);
    expect(AppLayout.navStyleFor(1000), NavStyle.sidebar);
  });

  test('页面边距和最小点击区域按设备形态区分', () {
    expect(AppLayout.pageInset(FormFactor.mobile), 16);
    expect(AppLayout.pageInset(FormFactor.desktop), 24);
    expect(AppLayout.minHitTarget(FormFactor.mobile), 44);
    expect(AppLayout.minHitTarget(FormFactor.desktop), 28);
  });

  test('界面密度的两档尺寸', () {
    final comfortable = DensityMetrics.of(UiDensity.comfortable);
    final compact = DensityMetrics.of(UiDensity.compact);
    expect(
      [
        comfortable.sidebarRow,
        comfortable.desktopListRow,
        comfortable.mobileListRow,
        comfortable.cardPadding,
      ],
      [34, 42, 60, 18],
    );
    expect(
      [
        compact.sidebarRow,
        compact.desktopListRow,
        compact.mobileListRow,
        compact.cardPadding,
      ],
      [30, 34, 52, 14],
    );
  });
}
