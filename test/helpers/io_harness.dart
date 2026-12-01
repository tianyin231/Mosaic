import 'package:flutter_test/flutter_test.dart';

/// 模块初始化、读数据目录时会真的读写文件。widget 测试默认用假时钟，
/// 真正的文件读写不会自己完成，要用 runAsync 放行一下，再把界面画完。
/// 每一步读写（exists、read、write）都要放行一轮，所以多来几轮。
Future<void> settleIo(WidgetTester tester, {int rounds = 10}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pumpAndSettle();
  }
}

/// 一连串很多步的读写（装插件、读插件文件）：每一步都快，但步数多，所以等得短、轮数多。
Future<void> settleManyIo(WidgetTester tester, {int rounds = 80}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 2)),
    );
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

/// 等到界面上出现 [finder]，最多 [timeout]（真的时间）。步数、快慢说不准的事用它：
/// 既放行真的读写，也推进假时钟（脚本插件的 Promise 靠定时器一步步走）。到时间还没有就失败。
Future<void> waitFor(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 10),
}) async {
  final sw = Stopwatch()..start();
  while (finder.evaluate().isEmpty) {
    if (sw.elapsed > timeout) {
      throw TestFailure('等了 ${timeout.inSeconds} 秒也没有出现：$finder');
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 20));
  }
  await tester.pumpAndSettle();
}
