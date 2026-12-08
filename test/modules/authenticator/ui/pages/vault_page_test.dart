import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/design/components/list_tile.dart';
import 'package:mosaic/design/components/text_field.dart';
import 'package:mosaic/modules/authenticator/domain/vault_data.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/vault_controller.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/vault_list.dart';

import '../../../../helpers/io_harness.dart';
import '../vault_harness.dart';

/// 电脑宽屏两栏（P6-4b）：左边列表、右边详情和原地编辑；编辑时列表点不了；
/// Ctrl+S、Esc；新建后回到两栏；窗口拖窄时没存的编辑不丢。
void main() {
  late VaultHarness h;

  setUp(() => h = VaultHarness());

  const wide = Size(1280, 900);
  const narrow = Size(700, 900);

  final seed = VaultData(
    entries: [
      testEntry('a', title: 'Alpha'),
      testEntry('b', title: 'Beta'),
    ],
  );

  // 选中的那一行（强调色的底）
  Finder selectedRow(String title) => find.byWidgetPredicate(
    (w) => w is AppListTile && w.selected && w.title == title,
  );

  Future<void> resize(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size * tester.view.devicePixelRatio;
    await tester.pumpAndSettle();
  }

  Future<void> pressSave(WidgetTester tester) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await settleIo(tester);
  }

  testWidgets('点一条在右边显示，列表还在；换一条；没有返回按钮', (tester) async {
    await h.pumpApp(tester, seed: seed);
    expect(find.text('选一条看看'), findsOneWidget);

    await tapText(tester, 'Alpha');
    expect(find.text('选一条看看'), findsNothing);
    expect(find.text('Alpha'), findsNWidgets(2)); // 列表里一行 + 右边的标题
    expect(find.text('Beta'), findsOneWidget);
    expect(find.text('编辑'), findsWidgets);
    expect(selectedRow('Alpha'), findsOneWidget);
    expect(find.bySemanticsLabel('返回'), findsNothing);

    await tapText(tester, 'Beta');
    expect(find.text('Beta'), findsNWidgets(2));
    expect(find.text('Alpha'), findsOneWidget);
    expect(selectedRow('Beta'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('右边原地编辑：列表点不了；Ctrl+S 存好变回详情', (tester) async {
    final container = await h.pumpApp(tester, seed: seed);
    await tapText(tester, 'Alpha');
    await tapText(tester, '编辑');
    await typeInto(tester, vaultField('比如 GitHub'), 'Alpha 2');

    // 编辑时点列表里的别的条目：没反应
    await tester.tap(find.text('Beta'), warnIfMissed: false);
    await settleIo(tester);
    expect(find.text('完成'), findsOneWidget);
    expect(selectedRow('Alpha'), findsOneWidget);

    await pressSave(tester);
    expect(vaultData(container).byId('a')!.title, 'Alpha 2');
    expect(find.text('完成'), findsNothing);
    expect(find.text('Alpha 2'), findsNWidgets(2));

    // 列表又能点了
    await tapText(tester, 'Beta');
    expect(selectedRow('Beta'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('Esc 取消：改过的先问一下，放弃后没存', (tester) async {
    final container = await h.pumpApp(tester, seed: seed);
    await tapText(tester, 'Alpha');
    // 一打开编辑就能按 Esc（焦点已经在表单里）；没改过直接回到详情
    await tapText(tester, '编辑');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settleIo(tester);
    expect(find.text('完成'), findsNothing);

    await tapText(tester, '编辑');
    await typeInto(tester, vaultField('比如 GitHub'), '改过的名字');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settleIo(tester);
    expect(find.text('放弃修改？'), findsOneWidget);
    await tapText(tester, '放弃修改');
    expect(find.text('编辑'), findsWidgets); // 详情（标题右边 + 空条目的提示里各一个）
    expect(vaultData(container).byId('a')!.title, 'Alpha');
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('右边删除：留在列表页，右边变回「选一条看看」', (tester) async {
    final container = await h.pumpApp(tester, seed: seed);
    await tapText(tester, 'Alpha');
    await tapTooltip(tester, '删除');
    expect(find.text('已移到「最近删除」'), findsOneWidget);
    expect(find.text('选一条看看'), findsOneWidget);
    expect(find.text('Beta'), findsOneWidget);
    expect(vaultData(container).byId('a')!.isDeleted, isTrue);
    await letToastsGo(tester);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('新建：整页表单，存好回到两栏，右边就是新的这条', (tester) async {
    await h.pumpApp(tester, seed: seed);
    await tapText(tester, '新建');
    expect(find.text('新建密码'), findsOneWidget);
    // 光标已经在名称上（编辑区自成焦点范围后，名称框照样拿到焦点）
    expect(
      tester.widget<EditableText>(vaultField('比如 GitHub')).focusNode.hasFocus,
      isTrue,
    );
    await typeInto(tester, vaultField('比如 GitHub'), 'Gamma');
    await tapText(tester, '完成');

    expect(find.text('新建密码'), findsNothing);
    expect(find.text('Gamma'), findsNWidgets(2));
    expect(selectedRow('Gamma'), findsOneWidget);
    expect(find.text('Alpha'), findsOneWidget); // 列表还在
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('编辑到一半窗口拖窄：编辑占满页面、内容不丢；存好回到列表，拖宽后右边还是它', (tester) async {
    final container = await h.pumpApp(tester, seed: seed);
    await tapText(tester, 'Alpha');
    await tapText(tester, '编辑');
    await typeInto(tester, vaultField('比如 GitHub'), '拖窄了');

    await resize(tester, narrow);
    expect(find.text('Beta'), findsNothing); // 只有编辑
    expect(find.text('拖窄了'), findsOneWidget);
    await tapText(tester, '完成');
    expect(vaultData(container).byId('a')!.title, '拖窄了');
    expect(find.text('Beta'), findsOneWidget); // 回到列表
    expect(find.text('编辑'), findsNothing);

    await resize(tester, wide);
    expect(find.text('拖窄了'), findsNWidgets(2));
    expect(selectedRow('拖窄了'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('窄窗口里点开一条，返回后拖宽：右边就是它', (tester) async {
    await h.pumpApp(tester, seed: seed, size: narrow);
    await tapText(tester, 'Beta');
    expect(find.bySemanticsLabel('返回'), findsOneWidget); // 推进来的条目页
    await tapTooltip(tester, '返回');
    await resize(tester, wide);
    expect(selectedRow('Beta'), findsOneWidget);
    expect(find.text('Beta'), findsNWidgets(2));
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('拖宽拖窄：搜索词还在', (tester) async {
    await h.pumpApp(tester, seed: seed);
    await typeInto(tester, vaultField('搜索名称、用户名、网址'), 'bet');
    expect(find.text('Alpha'), findsNothing);
    await resize(tester, narrow);
    expect(find.text('bet'), findsOneWidget);
    expect(find.text('Alpha'), findsNothing);
    expect(find.text('Beta'), findsOneWidget);
    await resize(tester, wide);
    expect(find.text('bet'), findsOneWidget);
    expect(find.text('Alpha'), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('列表顶上（UI-1、UI-2）：大标题和条数；搜索框单独一行、提示文字完整；左栏窄时提醒的按钮在文字下面', (
    tester,
  ) async {
    await h.pumpApp(tester, seed: seed);
    final field = find.widgetWithText(AppTextField, '搜索名称、用户名、网址');
    final list = find.byType(VaultList);
    expect(
      find.descendant(of: list, matching: find.text('密码')),
      findsOneWidget,
    );
    expect(find.text('2 条'), findsOneWidget);
    expect(
      tester.getRect(field).top,
      greaterThan(tester.getRect(find.text('新建')).bottom),
    );
    // 左栏窄：搜索框占满这一栏
    expect(
      tester.getSize(field).width,
      moreOrLessEquals(
        tester.getSize(list).width - 2 * 24 /* 页面边距 */,
        epsilon: 1,
      ),
    );
    final notice = find.textContaining('还没备份过。');
    expect(
      tester.getRect(find.text('以后再说')).top,
      greaterThan(tester.getRect(notice).bottom),
    );
    // 一行里能放下好几个字（以前被挤成一列，一行一两个字）
    expect(tester.getSize(notice).width, greaterThan(200));

    // 窄窗口、只有列表：地方够，搜索框和音乐页一样最宽 340，提醒的按钮在文字右边
    await resize(tester, narrow);
    expect(find.text('2 条'), findsOneWidget);
    expect(tester.getSize(field).width, lessThanOrEqualTo(340));
    expect(
      tester.getRect(find.text('以后再说')).left,
      greaterThan(tester.getRect(notice).right),
    );
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('还没有条目时不分栏', (tester) async {
    await h.pumpApp(tester);
    expect(find.text('还没有密码'), findsOneWidget);
    expect(find.text('选一条看看'), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('选的那条在别处被删了（右键菜单）：右边变回「选一条看看」', (tester) async {
    final container = await h.pumpApp(tester, seed: seed);
    await tapText(tester, 'Alpha');
    expect(find.text('Alpha'), findsNWidgets(2));
    unawaited(container.read(vaultControllerProvider.notifier).delete('a'));
    await settleIo(tester);
    expect(find.text('Alpha'), findsNothing);
    expect(find.text('选一条看看'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
}
