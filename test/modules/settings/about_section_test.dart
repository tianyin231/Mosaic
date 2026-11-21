import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/core/app_info.dart';
import 'package:mosaic/modules/settings/ui/pages/licenses_page.dart';
import 'package:mosaic/modules/settings/ui/sections/about_section.dart';

import 'settings_harness.dart';

void main() {
  setUp(() {
    LicenseRegistry.reset();
    LicenseRegistry.addLicense(() async* {
      yield const LicenseEntryWithLineBreaks([
        'Inter',
      ], 'SIL OPEN FONT LICENSE');
      yield const LicenseEntryWithLineBreaks(['go_router'], 'BSD 许可正文');
    });
  });
  tearDown(LicenseRegistry.reset);

  Future<void> showAbout(WidgetTester tester) async {
    await tester.ensureVisible(find.byType(AboutSection));
    await tester.pumpAndSettle();
  }

  testWidgets('显示名字和版本号', (tester) async {
    await pumpSettings(tester, size: const Size(800, 2400));
    await showAbout(tester);
    expect(find.text('版本 ${AppInfo.version}'), findsOneWidget);
  });

  testWidgets('开源许可：列出来，点一下展开，返回回到设置', (tester) async {
    await pumpSettings(tester, size: const Size(800, 2400));
    await showAbout(tester);
    await tester.tap(find.text('开源许可'));
    await tester.pumpAndSettle();
    expect(find.byType(LicensesPage), findsOneWidget);
    expect(find.text('Inter'), findsOneWidget);
    expect(find.text('go_router'), findsOneWidget);
    expect(find.text('BSD 许可正文'), findsNothing);

    await tester.tap(find.text('go_router'));
    await tester.pumpAndSettle();
    expect(find.text('BSD 许可正文'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('返回'));
    await tester.pumpAndSettle();
    expect(find.byType(LicensesPage), findsNothing);
    expect(find.byType(AboutSection), findsOneWidget);
  });
}
