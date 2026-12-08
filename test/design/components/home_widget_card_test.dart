import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/home_widget_card.dart';
import 'package:mosaic/design/icons/app_icons.dart';

import '../../helpers/theme_harness.dart';

void main() {
  group('HomeWidgetCard', () {
    Widget twoCards() => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(
          width: 300,
          child: HomeWidgetCard(title: '没有按钮', child: SizedBox(height: 40)),
        ),
        SizedBox(
          width: 300,
          child: HomeWidgetCard(
            title: '右上角有按钮',
            trailing: AppIconButton(
              icon: AppIcons.caretRight,
              tooltip: '全部',
              onPressed: () {},
            ),
            child: const SizedBox(height: 40),
          ),
        ),
      ],
    );

    testWidgets('电脑上并排的两张卡片：右上角有没有按钮，标题都在一条线上（UI-4）', (tester) async {
      await pumpThemed(tester, twoCards(), size: const Size(800, 400));
      expect(
        tester.getCenter(find.text('没有按钮')).dy,
        closeTo(tester.getCenter(find.text('右上角有按钮')).dy, 0.5),
      );
    });
  });

  group('HomeWidgetEmpty', () {
    Widget empty(double width) => SizedBox(
      width: width,
      child: HomeWidgetEmpty(
        icon: AppIcons.musicNotes,
        title: '还没有在放的歌',
        message: '从曲库里随机挑几首放',
        action: AppButton(label: '随便听听', onPressed: () {}),
      ),
    );

    testWidgets('宽的格子：图标、文字、按钮排成一行，按钮在右边', (tester) async {
      await pumpThemed(tester, empty(600));
      final title = tester.getRect(find.text('还没有在放的歌'));
      final button = tester.getRect(find.byType(AppButton));
      expect(button.left, greaterThan(title.right));
      expect(
        button.center.dy,
        closeTo(tester.getCenter(find.byType(Icon).first).dy, 1),
      );
    });

    testWidgets('窄的格子（手机、并排的窄格子）：按钮挪到下一行、靠左', (tester) async {
      await pumpThemed(
        tester,
        empty(300),
        formFactor: FormFactor.mobile,
        size: const Size(390, 600),
      );
      final message = tester.getRect(find.text('从曲库里随机挑几首放'));
      final button = tester.getRect(find.byType(AppButton));
      expect(button.top, greaterThan(message.bottom));
      expect(
        button.left,
        closeTo(tester.getRect(find.byType(HomeWidgetEmpty)).left, 0.5),
      );
    });
  });
}
