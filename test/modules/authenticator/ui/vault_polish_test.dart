import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/modules/authenticator/domain/vault_data.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/entry_avatar.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/vault_list.dart';

import 'vault_harness.dart';

/// 密码逐页打磨（UI-7）：头像按名字配颜色、新建页三个「添加」、备份提醒做小、
/// 手机顶上的按钮收进「⋯」
void main() {
  late VaultHarness h;

  setUp(() => h = VaultHarness());

  const phone = Size(390, 844);
  final android = TargetPlatformVariant.only(TargetPlatform.android);
  final windows = TargetPlatformVariant.only(TargetPlatform.windows);

  final seed = VaultData(
    entries: [
      testEntry('gh', title: 'GitHub'),
      testEntry('gm', title: 'Gmail'),
      testEntry('gh2', title: ' github '),
    ],
  );

  /// 列表里某一条头像的底色
  Color avatarColor(WidgetTester tester, String title) {
    final avatar = find.byWidgetPredicate(
      (w) => w is EntryAvatar && w.title == title,
    );
    final box = tester.widget<DecoratedBox>(
      find.descendant(of: avatar, matching: find.byType(DecoratedBox)).first,
    );
    return (box.decoration as BoxDecoration).color!;
  }

  testWidgets('头像按名字配颜色：同一个字开头的 GitHub、Gmail 不一样；名字一样（不管大小写）颜色一样', (
    tester,
  ) async {
    await h.pumpApp(tester, seed: seed);
    expect(avatarColor(tester, 'GitHub'), isNot(avatarColor(tester, 'Gmail')));
    expect(avatarColor(tester, 'GitHub'), avatarColor(tester, 'github'));
  }, variant: windows);

  testWidgets('新建页：「添加网址」「添加验证码」「添加字段」长一样、左边对齐、上下隔得一样远', (tester) async {
    await h.pumpApp(tester, size: const Size(1280, 1400));
    await tapText(tester, '新建');
    final labels = ['添加网址', '添加验证码', '添加字段'];
    final buttons = [
      for (final l in labels)
        tester.widget<AppButton>(
          find.ancestor(of: find.text(l), matching: find.byType(AppButton)),
        ),
    ];
    for (final b in buttons) {
      expect((b.variant, b.icon), (AppButtonVariant.plain, AppIcons.plus));
    }
    final rects = [for (final l in labels) tester.getRect(find.text(l))];
    expect(rects[1].left, rects[0].left);
    expect(rects[2].left, rects[0].left);
    expect(
      rects[2].top - rects[1].bottom,
      moreOrLessEquals(rects[1].top - rects[0].bottom, epsilon: 0.5),
    );
  }, variant: windows);

  testWidgets('手机：备份提醒是小小的一条；「×」是以后再说，「去备份」打开导入导出页', (tester) async {
    await h.pumpApp(tester, seed: seed, size: phone);
    final notice = find.textContaining('还没备份过：');
    final card = find.ancestor(of: notice, matching: find.byType(AppSurface));
    // 以前是一大块（三行字 + 一排大按钮，150 多），现在两行字 + 一个链接
    expect(tester.getSize(card.first).height, lessThan(120));
    // 字占满一行，「去备份」在字下面、和字左边对齐
    final link = tester.getRect(find.text('去备份'));
    expect(link.top, greaterThan(tester.getRect(notice).bottom));
    expect(
      link.left,
      moreOrLessEquals(tester.getRect(notice).left, epsilon: 0.5),
    );

    await tapText(tester, '去备份');
    expect(find.text('上次备份'), findsOneWidget);
    await tapTooltip(tester, '返回');
    await tapTooltip(tester, '以后再说');
    expect(notice, findsNothing);
  }, variant: android);

  testWidgets('手机：设了访问密码，标题「密码」不会被挤成「密…」；导入导出、最近删除在「⋯」里', (tester) async {
    // 小一点的手机、系统字体调大一点：按钮多的时候标题就被挤了
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await h.presetAccessPassword('1234');
    await h.pumpApp(tester, seed: seed, size: const Size(360, 780));
    await typeInto(tester, vaultField('访问密码'), '1234');
    await tapText(tester, '解锁');

    final title = find.descendant(
      of: find.byType(VaultList),
      matching: find.text('密码'),
    );
    expect(
      tester.renderObject<RenderParagraph>(title).didExceedMaxLines,
      isFalse,
    );
    expect(find.bySemanticsLabel('上锁'), findsOneWidget);
    expect(find.bySemanticsLabel('导入导出'), findsNothing);

    await tapTooltip(tester, '更多');
    expect(find.text('最近删除'), findsOneWidget);
    await tapText(tester, '导入导出');
    expect(find.text('上次备份'), findsOneWidget);
  }, variant: android);
}
