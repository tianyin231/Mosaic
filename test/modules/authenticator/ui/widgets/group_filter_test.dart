import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/modules/authenticator/domain/vault_data.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/vault_controller.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/group_filter.dart';

import '../../../../helpers/io_harness.dart';
import '../vault_harness.dart';

/// 按分组筛选（P6-4b）：列表上方的分组、未分组、和搜索一起用、分组没了回到全部。
void main() {
  late VaultHarness h;

  setUp(() => h = VaultHarness());

  final seed = VaultData(
    entries: [
      testEntry('a', title: 'Alpha', group: '工作'),
      testEntry('b', title: 'Beta', group: ' 工作'),
      testEntry('c', title: 'Gamma', group: '个人'),
      testEntry('d', title: 'Delta'),
    ],
  );

  // 列表行里也显示分组名：只在分组筛选那一排里找
  Finder chip(String label) => find.descendant(
    of: find.byType(GroupFilterBar),
    matching: find.text(label),
  );

  Future<void> tapChip(WidgetTester tester, String label) =>
      tapFinder(tester, chip(label));

  List<String> shownTitles() => [
    for (final t in ['Alpha', 'Beta', 'Gamma', 'Delta'])
      if (find.text(t).evaluate().isNotEmpty) t,
  ];

  testWidgets('点分组只看这一组；未分组；全部', (tester) async {
    await h.pumpApp(tester, seed: seed);
    // 全部、按拼音排的分组、未分组
    final chips = [
      for (final t in ['全部', '个人', '工作', '未分组']) tester.getTopLeft(chip(t)).dx,
    ];
    expect(chips, orderedEquals([...chips]..sort()));
    expect(shownTitles(), ['Alpha', 'Beta', 'Gamma', 'Delta']);

    await tapChip(tester, '工作');
    expect(shownTitles(), ['Alpha', 'Beta']);
    await tapChip(tester, '未分组');
    expect(shownTitles(), ['Delta']);
    await tapChip(tester, '全部');
    expect(shownTitles(), ['Alpha', 'Beta', 'Gamma', 'Delta']);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('和搜索一起用：分组里搜不到时能「搜全部」', (tester) async {
    await h.pumpApp(tester, seed: seed);
    await tapChip(tester, '工作');
    await typeInto(tester, vaultField('搜索名称、用户名、网址'), 'gam');
    expect(shownTitles(), isEmpty);
    expect(find.text('「工作」里没有找到「gam」'), findsOneWidget);

    await tapText(tester, '搜全部');
    expect(shownTitles(), ['Gamma']);
    expect(find.text('「工作」里没有找到「gam」'), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('选的分组没了（最后一条删了）：回到全部', (tester) async {
    final container = await h.pumpApp(tester, seed: seed);
    await tapChip(tester, '个人');
    expect(shownTitles(), ['Gamma']);

    unawaited(container.read(vaultControllerProvider.notifier).delete('c'));
    await settleIo(tester);
    expect(chip('个人'), findsNothing);
    expect(shownTitles(), ['Alpha', 'Beta', 'Delta']);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('一个分组都没有时不显示筛选', (tester) async {
    await h.pumpApp(
      tester,
      seed: VaultData(entries: [testEntry('a', title: 'Alpha')]),
    );
    expect(find.text('Alpha'), findsOneWidget);
    expect(find.byType(GroupFilterBar), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('手机：一行左右滑，不溢出；能筛', (tester) async {
    await h.pumpApp(
      tester,
      size: const Size(390, 844),
      seed: VaultData(
        entries: [
          for (var i = 0; i < 12; i++)
            testEntry('$i', title: '条目$i', group: '很长的分组名字$i'),
          testEntry('x', title: 'Delta'),
        ],
      ),
    );
    await tapChip(tester, '未分组');
    expect(find.text('Delta'), findsOneWidget);
    expect(find.text('条目0'), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
