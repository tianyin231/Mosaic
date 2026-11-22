import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/modules/demo/data/demo_init_log.dart';

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('demo_log_'));
  tearDown(() => dir.deleteSync(recursive: true));

  test('没有记录时返回空', () async {
    expect(await DemoInitLog(dir).read(), isEmpty);
  });

  test('追加记录，只留最近 keep 条，存成 UTC', () async {
    final log = DemoInitLog(dir, keep: 3);
    final start = DateTime.utc(2026, 11, 21, 8);
    for (var i = 0; i < 5; i++) {
      await log.record(start.add(Duration(minutes: i)));
    }
    final times = await log.read();
    expect(times, [
      start.add(const Duration(minutes: 2)),
      start.add(const Duration(minutes: 3)),
      start.add(const Duration(minutes: 4)),
    ]);
    expect(times.every((t) => t.isUtc), isTrue);
  });

  test('坏掉的行跳过', () async {
    File('${dir.path}/init_log.txt')
        .writeAsStringSync('garbage\n2026-11-21T08:00:00.000Z\n');
    expect(await DemoInitLog(dir).read(), [DateTime.utc(2026, 11, 21, 8)]);
  });
}
